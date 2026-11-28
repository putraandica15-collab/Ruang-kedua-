import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'bootstrap.dart';
import 'database/database_helper.dart';

const green = Color(0xFF27865A);
const green2 = Color(0xFF16A765);
const ink = Color(0xFF202A25);
const bg = Color(0xFFF7F8F7);
final money = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

Future<void> main() async {
  // No runZonedGuarded: the two handlers below cover every error path.
  WidgetsFlutterBinding.ensureInitialized();

  final log = await CrashLog.open(); // FIRST: a crash before this is invisible.
  installErrorHandlers(log);

  final AppDeps deps;
  try {
    deps = await bootstrap(); // the one blocker: open DB + restore session.
  } catch (e, st) {
    log.record('bootstrap failed: $e', st);
    runApp(StartupErrorApp(message: '$e'));
    return;
  }

  runApp(BarangBaikApp(initialUser: deps.initialUser));
}

class BarangBaikApp extends StatelessWidget {
  final Map<String,Object?>? initialUser;
  const BarangBaikApp({super.key, this.initialUser});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Barang Baik - Cerita Baru',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true, scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green),
      appBarTheme: const AppBarTheme(backgroundColor: bg, foregroundColor: ink, elevation: 0, centerTitle: false),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE7ECE8))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: green)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      ),
    ),
    home: Gate(initialUser: initialUser),
  );
}

class Gate extends StatefulWidget {
  final Map<String,Object?>? initialUser;
  const Gate({super.key, this.initialUser});
  @override State<Gate> createState() => _GateState();
}
class _GateState extends State<Gate> {
  Map<String,Object?>? user;
  @override void initState() { super.initState(); user = widget.initialUser; }
  @override Widget build(BuildContext context) {
    return user == null ? LoginScreen(onLogin: (u) => setState(()=>user=u)) : (user!['role']=='admin'
      ? AdminShell(user: user!, onLogout: _logout)
      : UserShell(user: user!, onLogout: _logout));
  }
  Future<void> _logout() async {
    final p=await SharedPreferences.getInstance(); await p.clear();
    if (mounted) setState(()=>user=null);
  }
}

class LoginScreen extends StatefulWidget {
  final ValueChanged<Map<String,Object?>> onLogin;
  const LoginScreen({super.key, required this.onLogin});
  @override State<LoginScreen> createState()=>_LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final email=TextEditingController(), pass=TextEditingController();
  bool busy=false, obscure=true;
  String? error;
  Future<void> submit() async {
    setState(()=>busy=true); error=null;
    final u=await DatabaseHelper.instance.login(email.text, pass.text);
    if (u==null) { setState(() { busy=false; error='Email atau password tidak sesuai.'; }); return; }
    final p=await SharedPreferences.getInstance(); await p.setInt('user_id', u['id'] as int);
    widget.onLogin(u);
  }
  @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Center(child:SingleChildScrollView(
    padding:const EdgeInsets.all(24), child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:430),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const SizedBox(height:24), const BrandMark(), const SizedBox(height:34),
      const Text('Selamat datang kembali!',style:TextStyle(fontSize:25,fontWeight:FontWeight.bold,color:ink)),
      const SizedBox(height:8), const Text('Masuk untuk menemukan barang baik berikutnya.',style:TextStyle(color:Colors.black54)),
      const SizedBox(height:26), const Text('Email'), const SizedBox(height:8),
      TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(hintText:'nama@email.com',prefixIcon:Icon(Icons.mail_outline))),
      const SizedBox(height:16), const Text('Password'), const SizedBox(height:8),
      TextField(controller:pass,obscureText:obscure,decoration:InputDecoration(hintText:'Masukkan password',prefixIcon:const Icon(Icons.lock_outline),suffixIcon:IconButton(onPressed:()=>setState(()=>obscure=!obscure),icon:Icon(obscure?Icons.visibility:Icons.visibility_off)))),
      if(error!=null) Padding(padding:const EdgeInsets.only(top:12),child:Text(error!,style:const TextStyle(color:Colors.red))),
      const SizedBox(height:22), FilledButton(onPressed:busy?null:submit,style:FilledButton.styleFrom(backgroundColor:green,padding:const EdgeInsets.all(16)),child:busy?const CircularProgressIndicator():const Text('Masuk')),
      const SizedBox(height:14), OutlinedButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>RegisterScreen(onRegistered:widget.onLogin))),child:const Text('Buat Akun Baru')),
      const SizedBox(height:24), const DemoHint(),
    ])),
  ))));
}

class DemoHint extends StatelessWidget {
  const DemoHint({super.key});
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xFFEAF5EE),borderRadius:BorderRadius.circular(14)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Akun admin demo',style:TextStyle(fontWeight:FontWeight.bold,color:green)),
    SizedBox(height:5),Text('Email: admin@barangbaik.local'),Text('Password: admin123'),
  ]));
}

class RegisterScreen extends StatefulWidget {
  final ValueChanged<Map<String,Object?>> onRegistered;
  const RegisterScreen({super.key,required this.onRegistered});
  @override State<RegisterScreen> createState()=>_RegisterScreenState();
}
class _RegisterScreenState extends State<RegisterScreen>{
  final name=TextEditingController(),email=TextEditingController(),pass=TextEditingController();
  String? error; bool busy=false;
  Future<void> submit() async {
    if(name.text.trim().isEmpty||email.text.trim().isEmpty||pass.text.length<6){setState(()=>error='Lengkapi data. Password minimal 6 karakter.');return;}
    setState(()=>busy=true);
    try {
      final id=await DatabaseHelper.instance.register(name.text,email.text,pass.text);
      final db=await DatabaseHelper.instance.database;
      final u=(await db.query('users',where:'id=?',whereArgs:[id])).first;
      final p=await SharedPreferences.getInstance(); await p.setInt('user_id',id);
      widget.onRegistered(u);
      if(mounted) Navigator.pop(context);
    } catch (_) {setState(()=>error='Email sudah digunakan.');}
    if(mounted)setState(()=>busy=false);
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Buat Akun')),body:ListView(padding:const EdgeInsets.all(20),children:[
    const Text('Gabung Barang Baik',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
    const SizedBox(height:20),TextField(controller:name,decoration:const InputDecoration(labelText:'Nama lengkap')),
    const SizedBox(height:12),TextField(controller:email,decoration:const InputDecoration(labelText:'Email')),
    const SizedBox(height:12),TextField(controller:pass,obscureText:true,decoration:const InputDecoration(labelText:'Password (min. 6 karakter)')),
    if(error!=null)Padding(padding:const EdgeInsets.all(8),child:Text(error!,style:const TextStyle(color:Colors.red))),
    const SizedBox(height:20),FilledButton(onPressed:busy?null:submit,child:const Text('Daftar Sekarang'))
  ]));
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key});
  @override Widget build(BuildContext context)=>Column(children:[
    Container(width:86,height:86,decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(25)),child:const Icon(Icons.shopping_bag_outlined,color:Colors.white,size:48)),
    const SizedBox(height:12),const Text('Barang Baik',style:TextStyle(fontSize:27,fontWeight:FontWeight.w800,color:green)),
    const Text('Cerita Baru',style:TextStyle(fontSize:17,color:green,fontWeight:FontWeight.w600)),
    const SizedBox(height:8),const Text('Beli • Jual • Berbagi',style:TextStyle(color:Colors.black54)),
  ]);
}

class UserShell extends StatefulWidget {
  final Map<String,Object?> user; final Future<void> Function() onLogout;
  const UserShell({super.key,required this.user,required this.onLogout});
  @override State<UserShell> createState()=>_UserShellState();
}
class _UserShellState extends State<UserShell>{
  int index=0;
  @override Widget build(BuildContext context){
    final pages=[
      HomeScreen(user:widget.user,onOpenSell:()=>setState(()=>index=3)),
      ChatsScreen(user:widget.user),
      FavoritesScreen(user:widget.user),
      SellScreen(user:widget.user),
      ProfileScreen(user:widget.user,onLogout:widget.onLogout),
    ];
    return Scaffold(body:pages[index],bottomNavigationBar:NavigationBar(
      selectedIndex:index,onDestinationSelected:(v)=>setState(()=>index=v),
      destinations:const[
        NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Beranda'),
        NavigationDestination(icon:Icon(Icons.chat_bubble_outline),selectedIcon:Icon(Icons.chat),label:'Chat'),
        NavigationDestination(icon:Icon(Icons.favorite_border),selectedIcon:Icon(Icons.favorite),label:'Favorit'),
        NavigationDestination(icon:Icon(Icons.add_circle_outline),selectedIcon:Icon(Icons.add_circle),label:'Jual'),
        NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Profil'),
      ],
    ));
  }
}

class HomeScreen extends StatefulWidget {
  final Map<String,Object?> user; final VoidCallback onOpenSell;
  const HomeScreen({super.key,required this.user,required this.onOpenSell});
  @override State<HomeScreen> createState()=>_HomeScreenState();
}
class _HomeScreenState extends State<HomeScreen>{
  final search=TextEditingController(); List<Map<String,Object?>> items=[]; List<Map<String,Object?>> cats=[]; bool loading=true;
  @override void initState(){super.initState();load();}
  Future<void> load()async{final d=DatabaseHelper.instance;final p=await d.products(query:search.text);final c=await d.categories();if(mounted)setState(() { items=p; cats=c; loading=false; });}
  @override Widget build(BuildContext context)=>SafeArea(child:RefreshIndicator(onRefresh:load,child:CustomScrollView(slivers:[
    SliverPadding(padding:const EdgeInsets.fromLTRB(18,16,18,8),sliver:SliverToBoxAdapter(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Halo, ${widget.user['name']}! 👋',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
        const Text('Temukan barang bekas berkualitas di sini.',style:TextStyle(color:Colors.black54)),
      ])),const CircleAvatar(backgroundColor:Color(0xFFE4F3E9),child:Icon(Icons.notifications_none,color:green))]),
      const SizedBox(height:18),TextField(controller:search,onSubmitted:(_)=>load(),decoration:InputDecoration(hintText:'Cari barang...',prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(onPressed:load,icon:const Icon(Icons.arrow_forward)))),
      const SizedBox(height:16),Container(height:112,padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[green,green2]),borderRadius:BorderRadius.circular(18)),child:Row(children:[
        const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[
          Text('Barang Bekas,\\nDampak Luar Biasa',style:TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.bold)),
          SizedBox(height:5),Text('Kurangi limbah, selamatkan bumi',style:TextStyle(color:Colors.white70,fontSize:11)),
        ])),Icon(Icons.public,size:64,color:Colors.white.withOpacity(.8))
      ])),
      const SizedBox(height:20),const SectionTitle('Kategori'),
      const SizedBox(height:10),SizedBox(height:82,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:cats.length,separatorBuilder:(_,__)=>const SizedBox(width:12),itemBuilder:(c,i){
        final icons=[Icons.devices,Icons.checkroom,Icons.chair,Icons.sports_soccer,Icons.menu_book,Icons.category];
        return Container(width:76,decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(icons[i%icons.length],color:green,size:27),const SizedBox(height:5),Text(cats[i]['name'] as String,textAlign:TextAlign.center,style:const TextStyle(fontSize:10))]));
      })),
      const SizedBox(height:20),const SectionTitle('Rekomendasi'),
      const SizedBox(height:10),
    ]))),
    if(loading) const SliverFillRemaining(child:Center(child:CircularProgressIndicator()))
    else if(items.isEmpty) const SliverFillRemaining(child:Center(child:Text('Belum ada produk. Jadilah yang pertama menjual!')))
    else SliverPadding(padding:const EdgeInsets.symmetric(horizontal:18),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((c,i)=>ProductCard(item:items[i],user:widget.user,onChanged:load),childCount:items.length),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,childAspectRatio:.72,crossAxisSpacing:12,mainAxisSpacing:12))),
    const SliverToBoxAdapter(child:SizedBox(height:20))
  ])));
}

class SectionTitle extends StatelessWidget{
 final String title;const SectionTitle(this.title,{super.key});
 @override Widget build(BuildContext context)=>Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold));
}

class ProductCard extends StatelessWidget{
 final Map<String,Object?> item,user; final VoidCallback onChanged;
 const ProductCard({super.key,required this.item,required this.user,required this.onChanged});
 @override Widget build(BuildContext context)=>InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ProductDetail(item:item,user:user,onChanged:onChanged))),borderRadius:BorderRadius.circular(16),child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFE9EEEA))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Expanded(child:Container(width:double.infinity,decoration:BoxDecoration(color:const Color(0xFFEAF3ED),borderRadius:const BorderRadius.vertical(top:Radius.circular(16))),child:item['image_path']!=null?ClipRRect(borderRadius:const BorderRadius.vertical(top:Radius.circular(16)),child:Image.file(File(item['image_path'] as String),fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Icon(Icons.image_outlined,size:55,color:green))):const Icon(Icons.shopping_bag_outlined,size:55,color:green))),
   Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text(item['title'] as String,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600)),
     const SizedBox(height:5),Text(money.format(item['price']),style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
     Text(item['condition'] as String,style:const TextStyle(color:Colors.black54,fontSize:11))
   ]))
 ])));
}

class ProductDetail extends StatelessWidget{
 final Map<String,Object?> item,user; final VoidCallback onChanged;
 const ProductDetail({super.key,required this.item,required this.user,required this.onChanged});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Detail Produk')),body:ListView(children:[
   Container(height:260,color:const Color(0xFFEAF3ED),child:item['image_path']!=null?Image.file(File(item['image_path'] as String),fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Icon(Icons.image,size:90,color:green)):const Icon(Icons.shopping_bag_outlined,size:90,color:green)),
   Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text(item['title'] as String,style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
     const SizedBox(height:8),Text(money.format(item['price']),style:const TextStyle(color:green,fontSize:23,fontWeight:FontWeight.bold)),
     const SizedBox(height:12),Wrap(spacing:8,children:[Chip(label:Text('Kondisi: ${item['condition']}'),avatar:const Icon(Icons.verified,color:green)),Chip(label:Text(item['category_name'] as String)),]),
     const Divider(height:28),const Text('Deskripsi',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
     const SizedBox(height:8),Text(item['description'] as String),
     const SizedBox(height:18),ListTile(contentPadding:EdgeInsets.zero,leading:const CircleAvatar(child:Icon(Icons.person)),title:Text(item['seller_name'] as String),subtitle:Text(item['location']?.toString()??'Lokasi tidak dicantumkan')),
     const SizedBox(height:16),Row(children:[
       Expanded(child:OutlinedButton.icon(onPressed:()async{await DatabaseHelper.instance.toggleFavorite(user['id'] as int,item['id'] as int);onChanged();ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Favorit diperbarui')));},icon:const Icon(Icons.favorite_border),label:const Text('Favorit'))),
       const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:()async{
         final sellerId=item['user_id'] as int; final buyerId=user['id'] as int;
         if(sellerId==buyerId){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ini produk milik Anda sendiri.')));return;}
         final chatId=await DatabaseHelper.instance.createOrGetChat(item['id'] as int,buyerId,sellerId);
         if(context.mounted)Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatThreadScreen(chatId:chatId,user:user,title:item['seller_name'] as String)));
       },icon:const Icon(Icons.chat_outlined),label:const Text('Chat'))),
     ]),
     const SizedBox(height:10),
     SizedBox(width:double.infinity,child:FilledButton(onPressed:()async{
       final sellerId=item['user_id'] as int; final buyerId=user['id'] as int;
       if(sellerId==buyerId){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Anda tidak dapat membeli produk sendiri.')));return;}
       final method=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
         title:const Text('Pilih metode pembayaran'),
         content:Column(mainAxisSize:MainAxisSize.min,children:[
           ListTile(leading:const Icon(Icons.local_shipping_outlined),title:const Text('COD (Bayar di tempat)'),onTap:()=>Navigator.pop(ctx,'COD')),
           ListTile(leading:const Icon(Icons.account_balance),title:const Text('Transfer bank (simulasi)'),onTap:()=>Navigator.pop(ctx,'Transfer Bank')),
         ])));
       if(method==null)return;
       await DatabaseHelper.instance.createTransaction(productId:item['id'] as int,buyerId:buyerId,sellerId:sellerId,total:item['price'] as int,paymentMethod:method);
       if(context.mounted)showDialog(context:context,builder:(ctx)=>AlertDialog(title:const Text('Pesanan dibuat!'),content:Text('Metode: $method\nPembayaran demo. Tidak ada uang yang ditransfer.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('OK'))]));
     },style:FilledButton.styleFrom(backgroundColor:green,padding:const EdgeInsets.all(15)),child:const Text('Beli Sekarang')))
     ])
   ]))
 ]));
}


class ChatsScreen extends StatefulWidget {
  final Map<String,Object?> user;
  const ChatsScreen({super.key, required this.user});
  @override State<ChatsScreen> createState()=>_ChatsScreenState();
}
class _ChatsScreenState extends State<ChatsScreen> {
  List<Map<String,Object?>> rows=[];
  @override void initState(){super.initState();load();}
  Future<void> load() async {
    final r=await DatabaseHelper.instance.chatsForUser(widget.user['id'] as int);
    if(mounted)setState(()=>rows=r);
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Chat Saya'),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),
    body:rows.isEmpty?const Center(child:Text('Belum ada percakapan. Buka produk lalu tekan Chat Penjual.')):
      ListView.separated(padding:const EdgeInsets.all(16),itemCount:rows.length,separatorBuilder:(_,__)=>const Divider(),
        itemBuilder:(c,i){final r=rows[i];return ListTile(
          leading:const CircleAvatar(backgroundColor:Color(0xFFE5F3E9),child:Icon(Icons.person,color:green)),
          title:Text(r['other_name']?.toString()??'Pengguna'),
          subtitle:Text('${r['product_title']} • ${r['last_message']??'Mulai percakapan'}',maxLines:1,overflow:TextOverflow.ellipsis),
          onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatThreadScreen(chatId:r['id'] as int,user:widget.user,title:r['other_name']?.toString()??'Chat'))).then((_)=>load()),
        );}),
  );
}

class ChatThreadScreen extends StatefulWidget {
  final int chatId; final Map<String,Object?> user; final String title;
  const ChatThreadScreen({super.key,required this.chatId,required this.user,required this.title});
  @override State<ChatThreadScreen> createState()=>_ChatThreadScreenState();
}
class _ChatThreadScreenState extends State<ChatThreadScreen> {
  final controller=TextEditingController(); final scroll=ScrollController();
  List<Map<String,Object?>> rows=[];
  @override void initState(){super.initState();load();}
  Future<void> load() async {final r=await DatabaseHelper.instance.messages(widget.chatId);if(mounted)setState(()=>rows=r);}
  // Refreshes local SQLite messages while this chat screen remains open.
  // This is not cross-device realtime messaging.

  Future<void> send() async {
    final body=controller.text.trim();if(body.isEmpty)return;
    controller.clear();
    await DatabaseHelper.instance.sendMessage(widget.chatId,widget.user['id'] as int,body);
    await load();
    if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent+100,duration:const Duration(milliseconds:200),curve:Curves.easeOut);
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.title),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),
    body:Column(children:[
      Expanded(child:rows.isEmpty?const Center(child:Text('Mulai percakapan dengan mengirim pesan.')):
        ListView.builder(controller:scroll,padding:const EdgeInsets.all(16),itemCount:rows.length,itemBuilder:(c,i){
          final m=rows[i];final mine=m['sender_id']==widget.user['id'];
          return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(
            constraints:const BoxConstraints(maxWidth:290),margin:const EdgeInsets.only(bottom:10),
            padding:const EdgeInsets.symmetric(horizontal:14,vertical:10),
            decoration:BoxDecoration(color:mine?const Color(0xFFDDF2E4):Colors.white,borderRadius:BorderRadius.circular(15)),
            child:Text(m['body'] as String),
          ));
        })),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(12,8,12,12),child:Row(children:[
        Expanded(child:TextField(controller:controller,minLines:1,maxLines:4,decoration:const InputDecoration(hintText:'Tulis pesan...'))),
        const SizedBox(width:8),IconButton.filled(onPressed:send,style:IconButton.styleFrom(backgroundColor:green),icon:const Icon(Icons.send,color:Colors.white))
      ])))
    ]),
  );
}

class MyTransactionsScreen extends StatefulWidget {
  final Map<String,Object?> user;
  const MyTransactionsScreen({super.key,required this.user});
  @override State<MyTransactionsScreen> createState()=>_MyTransactionsScreenState();
}
class _MyTransactionsScreenState extends State<MyTransactionsScreen> {
  List<Map<String,Object?>> rows=[];
  @override void initState(){super.initState();load();}
  Future<void> load()async{final r=await DatabaseHelper.instance.transactionsForUser(widget.user['id'] as int);if(mounted)setState(()=>rows=r);}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Pesanan & Transaksi'),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),
    body:rows.isEmpty?const Center(child:Text('Belum ada transaksi.')):ListView.builder(padding:const EdgeInsets.all(16),itemCount:rows.length,itemBuilder:(c,i){
      final r=rows[i];final isBuyer=r['buyer_id']==widget.user['id'];
      return Card(child:ListTile(
        leading:const CircleAvatar(backgroundColor:Color(0xFFE5F3E9),child:Icon(Icons.receipt_long,color:green)),
        title:Text(r['product_title'] as String),
        subtitle:Text('${isBuyer?'Penjual':'Pembeli'}: ${isBuyer?r['seller_name']:r['buyer_name']}\\n${r['payment_method']} • ${r['status']}'),
        isThreeLine:true,trailing:Text(money.format(r['total']),style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
      ));
    }),
  );
}

class FavoritesScreen extends StatefulWidget{
 final Map<String,Object?> user;const FavoritesScreen({super.key,required this.user});
 @override State<FavoritesScreen> createState()=>_FavoritesScreenState();
}
class _FavoritesScreenState extends State<FavoritesScreen>{
 List<Map<String,Object?>> items=[];@override void initState(){super.initState();load();}
 Future<void> load()async{final x=await DatabaseHelper.instance.favorites(widget.user['id'] as int);if(mounted)setState(()=>items=x);}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Favorit Saya')),body:items.isEmpty?const Center(child:Text('Belum ada produk favorit')):ListView.builder(padding:const EdgeInsets.all(16),itemCount:items.length,itemBuilder:(c,i)=>Padding(padding:const EdgeInsets.only(bottom:10),child:ProductCard(item:items[i],user:widget.user,onChanged:load))));
}

class SellScreen extends StatefulWidget{
 final Map<String,Object?> user;const SellScreen({super.key,required this.user});
 @override State<SellScreen> createState()=>_SellScreenState();
}
class _SellScreenState extends State<SellScreen>{
 final title=TextEditingController(),price=TextEditingController(),desc=TextEditingController(),location=TextEditingController(text:'Palembang');
 List<Map<String,Object?>> cats=[];int? category;String condition='Sangat Baik';String? imagePath;bool busy=false;
 @override void initState(){super.initState();DatabaseHelper.instance.categories().then((v)=>setState(()=>cats=v));}
 Future<void> pick()async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:80);if(x!=null)setState(()=>imagePath=x.path);}
 Future<void> submit()async{
  if(title.text.trim().isEmpty||price.text.isEmpty||desc.text.trim().isEmpty||category==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Lengkapi semua data wajib.')));return;}
  setState(()=>busy=true);
  await DatabaseHelper.instance.addProduct({'user_id':widget.user['id'],'category_id':category,'title':title.text.trim(),'description':desc.text.trim(),'price':int.tryParse(price.text)??0,'condition':condition,'image_path':imagePath,'location':location.text.trim(),'status':'pending','created_at':DateTime.now().toIso8601String()});
  if(mounted){setState(()=>busy=false);title.clear();price.clear();desc.clear();setState(()=>imagePath=null);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Produk dikirim untuk ditinjau admin.')));}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Jual Barang')),body:ListView(padding:const EdgeInsets.all(18),children:[
   InkWell(onTap:pick,child:Container(height:150,decoration:BoxDecoration(color:Colors.white,border:Border.all(color:green.withOpacity(.4),style:BorderStyle.solid),borderRadius:BorderRadius.circular(16)),child:imagePath==null?const Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.camera_alt,color:green,size:34),SizedBox(height:8),Text('Upload Foto Barang'),Text('Ketuk untuk memilih foto',style:TextStyle(color:Colors.black54,fontSize:12))]):ClipRRect(borderRadius:BorderRadius.circular(16),child:Image.file(File(imagePath!),fit:BoxFit.cover)))),
   const SizedBox(height:18),const Text('Nama Barang *'),const SizedBox(height:7),TextField(controller:title,decoration:const InputDecoration(hintText:'Contoh: Sepatu Sneakers')),
   const SizedBox(height:14),const Text('Kategori *'),const SizedBox(height:7),DropdownButtonFormField<int>(value:category,decoration:const InputDecoration(hintText:'Pilih kategori'),items:cats.map((c)=>DropdownMenuItem(value:c['id'] as int,child:Text(c['name'] as String))).toList(),onChanged:(v)=>setState(()=>category=v)),
   const SizedBox(height:14),const Text('Harga *'),const SizedBox(height:7),TextField(controller:price,keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],decoration:const InputDecoration(prefixText:'Rp ',hintText:'Masukkan harga')),
   const SizedBox(height:14),const Text('Kondisi Barang *'),const SizedBox(height:7),DropdownButtonFormField<String>(value:condition,decoration:const InputDecoration(),items:['Baru','Sangat Baik','Baik','Cukup'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>condition=v??'Baik')),
   const SizedBox(height:14),const Text('Lokasi'),const SizedBox(height:7),TextField(controller:location,decoration:const InputDecoration(hintText:'Kota')),
   const SizedBox(height:14),const Text('Deskripsi *'),const SizedBox(height:7),TextField(controller:desc,maxLines:4,decoration:const InputDecoration(hintText:'Ceritakan kondisi barang...')),
   const SizedBox(height:22),FilledButton(onPressed:busy?null:submit,style:FilledButton.styleFrom(backgroundColor:green,padding:const EdgeInsets.all(16)),child:busy?const CircularProgressIndicator():const Text('Posting Barang'))
 ]));
}

class ProfileScreen extends StatelessWidget{
 final Map<String,Object?> user;final Future<void> Function() onLogout;
 const ProfileScreen({super.key,required this.user,required this.onLogout});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Profil')),body:ListView(padding:const EdgeInsets.all(18),children:[
  const SizedBox(height:12),CircleAvatar(radius:42,backgroundColor:const Color(0xFFE1F2E7),child:Text((user['name'] as String).substring(0,1).toUpperCase(),style:const TextStyle(fontSize:30,color:green,fontWeight:FontWeight.bold))),
  const SizedBox(height:12),Center(child:Text(user['name'] as String,style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold))),
  Center(child:Text(user['email'] as String,style:const TextStyle(color:Colors.black54))),
  const SizedBox(height:24),Card(child:Column(children:[
    ListTile(leading:const Icon(Icons.receipt_long),title:const Text('Pesanan & Transaksi Saya'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>MyTransactionsScreen(user:user))),),
    const Divider(height:1),ListTile(leading:const Icon(Icons.storefront),title:const Text('Toko Saya'),trailing:const Icon(Icons.chevron_right),onTap:()=>_msg(context,'Produk yang kamu jual sedang dalam pengembangan.')),
    const Divider(height:1),ListTile(leading:const Icon(Icons.help_outline),title:const Text('Bantuan'),trailing:const Icon(Icons.chevron_right),onTap:()=>_msg(context,'Hubungi admin Barang Baik.')),
  ])),
  const SizedBox(height:16),OutlinedButton.icon(onPressed:()=>onLogout(),icon:const Icon(Icons.logout),label:const Text('Keluar')),
 ]));
}
void _msg(BuildContext c,String s)=>ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(s)));

class AdminShell extends StatefulWidget{
 final Map<String,Object?> user;final Future<void> Function() onLogout;
 const AdminShell({super.key,required this.user,required this.onLogout});
 @override State<AdminShell> createState()=>_AdminShellState();
}
class _AdminShellState extends State<AdminShell>{
 int index=0;
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Admin Dashboard'),actions:[IconButton(onPressed:()=>widget.onLogout(),icon:const Icon(Icons.logout))]),
  body:IndexedStack(index:index,children:[AdminOverview(),AdminProducts(),AdminUsers(),AdminTransactions()]),
  bottomNavigationBar:NavigationBar(selectedIndex:index,onDestinationSelected:(v)=>setState(()=>index=v),destinations:const[
   NavigationDestination(icon:Icon(Icons.dashboard_outlined),label:'Dashboard'),
   NavigationDestination(icon:Icon(Icons.inventory_2_outlined),label:'Produk'),
   NavigationDestination(icon:Icon(Icons.people_outline),label:'Pengguna'),
   NavigationDestination(icon:Icon(Icons.receipt_long),label:'Transaksi'),
  ]),
 );
}

class AdminOverview extends StatefulWidget{const AdminOverview({super.key});@override State<AdminOverview> createState()=>_AdminOverviewState();}
class _AdminOverviewState extends State<AdminOverview>{
 Map<String,int> stats={};List<Map<String,Object?>> pending=[];
 @override void initState(){super.initState();load();}
 Future<void> load()async{final s=await DatabaseHelper.instance.stats();final p=await DatabaseHelper.instance.products(status:'pending');if(mounted)setState(() { stats=s; pending=p; });}
 @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(18),children:[
  const Text('Ringkasan marketplace',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
  const Text('Pantau aktivitas Barang Baik hari ini.',style:TextStyle(color:Colors.black54)),
  const SizedBox(height:18),GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,childAspectRatio:1.55,crossAxisSpacing:12,mainAxisSpacing:12,children:[
   StatCard('Pengguna',stats['users']??0,Icons.people_alt_outlined,green),
   StatCard('Semua Produk',stats['products']??0,Icons.inventory_2_outlined,Colors.blue),
   StatCard('Menunggu Review',stats['pending']??0,Icons.pending_actions,Colors.orange),
   StatCard('Transaksi',stats['transactions']??0,Icons.receipt_long,Colors.purple),
  ]),
  const SizedBox(height:24),const Text('Produk menunggu persetujuan',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
  const SizedBox(height:8),if(pending.isEmpty)const Padding(padding:EdgeInsets.all(18),child:Text('Tidak ada produk yang menunggu review.'))
  else ...pending.map((p)=>Card(child:ListTile(title:Text(p['title'] as String),subtitle:Text('${p['seller_name']} • ${money.format(p['price'])}'),trailing:const Icon(Icons.chevron_right),onTap:()=>_review(context,p,load)))),
 ]));
}
class StatCard extends StatelessWidget{
 final String label;final int value;final IconData icon;final Color color;
 const StatCard(this.label,this.value,this.icon,this.color,{super.key});
 @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
  Icon(icon,color:color),Text('$value',style:const TextStyle(fontSize:25,fontWeight:FontWeight.bold)),Text(label,style:const TextStyle(color:Colors.black54,fontSize:12))
 ]));
}
Future<void> _review(BuildContext context,Map<String,Object?> p,VoidCallback refresh)async{
 await showModalBottomSheet(context:context,builder:(c)=>Padding(padding:const EdgeInsets.all(20),child:Wrap(spacing:10,runSpacing:10,children:[
  Text(p['title'] as String,style:const TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
  Text(p['description'] as String),Text(money.format(p['price'])),
  Row(children:[
   Expanded(child:OutlinedButton(onPressed:()async{await DatabaseHelper.instance.updateProductStatus(p['id'] as int,'rejected');if(c.mounted)Navigator.pop(c);refresh();},child:const Text('Tolak'))),
   const SizedBox(width:10),Expanded(child:FilledButton(onPressed:()async{await DatabaseHelper.instance.updateProductStatus(p['id'] as int,'approved');if(c.mounted)Navigator.pop(c);refresh();},child:const Text('Setujui')))
  ])
 ])));
}

class AdminProducts extends StatefulWidget{const AdminProducts({super.key});@override State<AdminProducts> createState()=>_AdminProductsState();}
class _AdminProductsState extends State<AdminProducts>{
 List<Map<String,Object?>> rows=[];@override void initState(){super.initState();load();}
 Future<void> load()async{final r=await DatabaseHelper.instance.allProducts();if(mounted)setState(()=>rows=r);}
 @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),children:[
  const Text('Manajemen Produk',style:TextStyle(fontSize:21,fontWeight:FontWeight.bold)),const SizedBox(height:12),
  ...rows.map((p)=>Card(child:ListTile(title:Text(p['title'] as String),subtitle:Text('${p['seller_name']} • ${p['status']}'),leading:const Icon(Icons.inventory_2,color:green),trailing:PopupMenuButton<String>(onSelected:(v)async{if(v=='delete')await DatabaseHelper.instance.deleteProduct(p['id'] as int);else await DatabaseHelper.instance.updateProductStatus(p['id'] as int,v);load();},itemBuilder:(_)=>const[
   PopupMenuItem(value:'approved',child:Text('Setujui')),PopupMenuItem(value:'rejected',child:Text('Tolak')),PopupMenuItem(value:'pending',child:Text('Jadikan pending')),PopupMenuItem(value:'delete',child:Text('Hapus'))
  ]))))
 ]));
}

class AdminTransactions extends StatefulWidget {
  const AdminTransactions({super.key});
  @override State<AdminTransactions> createState()=>_AdminTransactionsState();
}
class _AdminTransactionsState extends State<AdminTransactions> {
  List<Map<String,Object?>> rows=[];
  @override void initState(){super.initState();load();}
  Future<void> load()async{final r=await DatabaseHelper.instance.allTransactions();if(mounted)setState(()=>rows=r);}
  @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),children:[
    const Text('Manajemen Transaksi',style:TextStyle(fontSize:21,fontWeight:FontWeight.bold)),
    const SizedBox(height:12),
    if(rows.isEmpty)const Text('Belum ada transaksi.')
    else ...rows.map((r)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(r['product_title'] as String,style:const TextStyle(fontWeight:FontWeight.bold)),
      const SizedBox(height:5),Text('Pembeli: ${r['buyer_name']} • Penjual: ${r['seller_name']}'),
      Text('${money.format(r['total'])} • ${r['payment_method']} • ${r['payment_status']}'),
      const SizedBox(height:8),Row(children:[
        Expanded(child:Text('Status: ${r['status']}')),
        PopupMenuButton<String>(onSelected:(v)async{await DatabaseHelper.instance.updateTransactionStatus(r['id'] as int,v);load();},itemBuilder:(_)=>const[
          PopupMenuItem(value:'pending',child:Text('Pending')),
          PopupMenuItem(value:'processed',child:Text('Diproses')),
          PopupMenuItem(value:'shipped',child:Text('Dikirim')),
          PopupMenuItem(value:'completed',child:Text('Selesai')),
          PopupMenuItem(value:'cancelled',child:Text('Dibatalkan')),
        ])
      ])
    ]))))
  ]));
}

class AdminUsers extends StatefulWidget{const AdminUsers({super.key});@override State<AdminUsers> createState()=>_AdminUsersState();}
class _AdminUsersState extends State<AdminUsers>{
 List<Map<String,Object?>> rows=[];@override void initState(){super.initState();load();}
 Future<void> load()async{final r=await DatabaseHelper.instance.users();if(mounted)setState(()=>rows=r);}
 @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),children:[
  const Text('Manajemen Pengguna',style:TextStyle(fontSize:21,fontWeight:FontWeight.bold)),const SizedBox(height:12),
  ...rows.map((u)=>Card(child:ListTile(leading:CircleAvatar(child:Text((u['name'] as String).substring(0,1).toUpperCase())),title:Text(u['name'] as String),subtitle:Text('${u['email']} • ${u['role']}'),trailing:u['role']=='admin'?const Icon(Icons.shield,color:green):IconButton(icon:const Icon(Icons.delete_outline,color:Colors.red),onPressed:()async{await DatabaseHelper.instance.deleteUser(u['id'] as int);load();}))))
 ]));
}
