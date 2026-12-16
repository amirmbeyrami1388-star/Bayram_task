import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotifyService.init();
  runApp(const BayramApp());
}

const bg = Color(0xFF090D1B);
const panel = Color(0xFF171D32);
const purple = Color(0xFF9D80FF);
const mint = Color(0xFF54DDB0);

class NotifyService {
  static final plugin = FlutterLocalNotificationsPlugin();
  static Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await plugin.initialize(settings);
    await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  }
  static Future<void> remind(String title, String body, int id) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails('bayram_reminders', 'یادآورهای بایرام',
        channelDescription: 'یادآور مطالعه و برنامه درسی',
        importance: Importance.high, priority: Priority.high),
    );
    await plugin.show(id, title, body, details);
  }
}

class StudyTask {
  StudyTask(this.title, {this.done = false});
  String title;
  bool done;
  Map<String, dynamic> toJson() => {'title': title, 'done': done};
  factory StudyTask.fromJson(Map<String, dynamic> j) => StudyTask(j['title'], done: j['done'] ?? false);
}

class BayramApp extends StatelessWidget {
  const BayramApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false, title: 'بایرام تسک',
    theme: ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: purple, brightness: Brightness.dark),
      textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Roboto'),
    ),
    home: const Dashboard(),
  );
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final tasks = <StudyTask>[
    StudyTask('مطالعه ریاضی · فصل تابع'),
    StudyTask('فیزیک · حرکت‌شناسی', done: true),
    StudyTask('۲۰ تست شیمی'),
    StudyTask('مرور زیست‌شناسی'),
  ];
  final subjects = <String, int>{'ریاضی': 90, 'فیزیک': 60, 'زیست‌شناسی': 90, 'شیمی': 60};
  final correctCtrl = TextEditingController(text: '18');
  final wrongCtrl = TextEditingController(text: '7');
  final goalCtrl = TextEditingController(text: 'قبولی در رشته و دانشگاه دلخواه');
  final taskCtrl = TextEditingController();
  Timer? ticker;
  int remaining = 25 * 60;
  int selectedMinutes = 25;
  String selectedSubject = 'ریاضی';
  bool running = false;
  int correct = 18, wrong = 7;
  int goal = 35;
  int nav = 0;
  List<double> trend = [1.2,2.4,1.8,3.5,2.8,4.3,3.9,5.2,4.5,6.2,5.8,7.1];

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList('tasks');
    if (raw != null) {
      setState(() {
        tasks
          ..clear()
          ..addAll(raw.map((s) {
            final row = Uri.splitQueryString(s);
            return StudyTask(row['title'] ?? '', done: row['done'] == 'true');
          }));
      });
    }
  }
  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList('tasks', tasks.map((t) => 'title=${Uri.encodeComponent(t.title)}&done=${t.done}').toList());
  }
  @override void dispose() { ticker?.cancel(); correctCtrl.dispose(); wrongCtrl.dispose(); goalCtrl.dispose(); taskCtrl.dispose(); super.dispose(); }

  void startTimer() {
    if (running) return;
    if (remaining <= 0) remaining = selectedMinutes * 60;
    setState(() => running = true);
    ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (remaining <= 1) {
        t.cancel();
        setState(() { remaining = 0; running = false; });
        NotifyService.remind('زمان مطالعه تمام شد', 'آفرین! زمان استراحت یا انتخاب درس بعدی است.', 99);
      } else { setState(() => remaining--); }
    });
  }
  void pauseTimer() { ticker?.cancel(); setState(() => running = false); }
  void resetTimer() { ticker?.cancel(); setState(() { running=false; remaining=selectedMinutes*60; }); }
  void chooseSubject(String name, int minutes) {
    pauseTimer();
    setState(() { selectedSubject=name; selectedMinutes=minutes; remaining=minutes*60; });
  }
  int get done => tasks.where((t)=>t.done).length;
  int get accuracy => correct+wrong==0 ? 0 : (correct*100/(correct+wrong)).round();

  @override Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      body: SafeArea(child: CustomScrollView(slivers: [
        SliverPadding(padding: const EdgeInsets.fromLTRB(18,16,18,24), sliver: SliverList(delegate: SliverChildListDelegate([
          Row(children: [
            const _Logo3D(),
            const SizedBox(width: 12),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('BAYRAM', style: TextStyle(fontSize:21,fontWeight:FontWeight.w900,letterSpacing:2)),
              Text('T A S K   P R O', style: TextStyle(color:purple,fontSize:10,fontWeight:FontWeight.bold)),
            ])),
            IconButton(onPressed:()=>NotifyService.remind('یادآور بایرام','وقت مطالعه است!',1), icon: const Icon(Icons.notifications_active_outlined,color:purple)),
          ]),
          const SizedBox(height:20),
          _HeroCard(done:done,total:tasks.length,accuracy:accuracy),
          const SizedBox(height:20),
          _sectionTitle('برنامه درسی امروز','SCHEDULE'),
          const SizedBox(height:10),
          ...subjects.entries.map((e) => _SubjectTile(
            name:e.key, minutes:e.value, selected:selectedSubject==e.key,
            onTap:()=>chooseSubject(e.key,e.value))),
          const SizedBox(height:20),
          _sectionTitle('تایمر تمرکز','FOCUS TIMER'),
          const SizedBox(height:10),
          _TimerCard(remaining:remaining, total:selectedMinutes*60, running:running,
            subject:selectedSubject, onStart:startTimer, onPause:pauseTimer, onReset:resetTimer),
          const SizedBox(height:20),
          _sectionTitle('وظایف امروز','DAILY TASKS'),
          const SizedBox(height:10),
          _GlassPanel(child: Column(children: [
            ...tasks.asMap().entries.map((entry) => CheckboxListTile(
              value:entry.value.done, activeColor:mint, contentPadding:EdgeInsets.zero,
              title:Text(entry.value.title,style:TextStyle(decoration:entry.value.done?TextDecoration.lineThrough:null,color:entry.value.done?Colors.white54:Colors.white)),
              onChanged:(v)=>setState((){entry.value.done=v??false;_save();}))),
            Row(children:[
              Expanded(child:TextField(controller:taskCtrl,decoration:const InputDecoration(hintText:'وظیفه درسی جدید',isDense:true))),
              IconButton(onPressed:(){if(taskCtrl.text.trim().isNotEmpty){setState(()=>tasks.add(StudyTask(taskCtrl.text.trim())));taskCtrl.clear();_save();}},icon:const Icon(Icons.add_circle,color:purple,size:32))
            ])
          ])),
          const SizedBox(height:20),
          _sectionTitle('روند پیشرفت','PERFORMANCE'),
          const SizedBox(height:10),
          _GlassPanel(child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('نمودار ساعات مطالعه',style:TextStyle(color:Colors.white70)),
            const SizedBox(height:8),
            SizedBox(height:190,child:LineChart(LineChartData(
              minY:0, gridData:FlGridData(show:true,drawVerticalLine:false,getDrawingHorizontalLine:(v)=>FlLine(color:Colors.white10,strokeWidth:1)),
              borderData:FlBorderData(show:false),
              titlesData:FlTitlesData(leftTitles:const AxisTitles(sideTitles:SideTitles(showTitles:true,reservedSize:28)),
                rightTitles:const AxisTitles(sideTitles:SideTitles(showTitles:false)),
                topTitles:const AxisTitles(sideTitles:SideTitles(showTitles:false)),
                bottomTitles:AxisTitles(sideTitles:SideTitles(showTitles:true,interval:2,getTitlesWidget:(v,m)=>Text('${v.toInt()+1}',style:const TextStyle(color:Colors.white38,fontSize:9))))),
              lineBarsData:[LineChartBarData(
                spots:trend.asMap().entries.map((e)=>FlSpot(e.key,e.value)).toList(),
                isCurved:true, curveSmoothness:.32, color:mint, barWidth:3,
                dotData:FlDotData(show:true), belowBarData:BarAreaData(show:true,gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[mint.withOpacity(.28),mint.withOpacity(0)]))
              )],
            ))),
            const SizedBox(height:8),
            Text('روند نمونه؛ با ثبت جلسات واقعی تکمیل می‌شود.',style:TextStyle(color:Colors.white38,fontSize:11))
          ])),
          const SizedBox(height:20),
          _sectionTitle('آمار تست‌ها','TEST ANALYTICS'),
          const SizedBox(height:10),
          _GlassPanel(child:Column(children:[
            Row(children:[
              Expanded(child:_numberField('درست',correctCtrl)),
              const SizedBox(width:10),
              Expanded(child:_numberField('غلط',wrongCtrl)),
            ]),
            const SizedBox(height:12),
            FilledButton(onPressed:(){setState((){correct=int.tryParse(correctCtrl.text)??0;wrong=int.tryParse(wrongCtrl.text)??0;});},child:const Text('تحلیل آزمون')),
            const SizedBox(height:8),
            Text('درصد پاسخ صحیح: $accuracy٪',style:const TextStyle(color:mint,fontWeight:FontWeight.bold)),
            const SizedBox(height:8),
            ClipRRect(borderRadius:BorderRadius.circular(20),child:LinearProgressIndicator(value:accuracy/100,minHeight:10,color:mint,backgroundColor:Colors.white12))
          ])),
          const SizedBox(height:20),
          _sectionTitle('هدف بلندمدت','LONG TERM GOAL'),
          const SizedBox(height:10),
          _GlassPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            TextField(controller:goalCtrl,decoration:const InputDecoration(labelText:'هدف اصلی')),
            const SizedBox(height:12),
            Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('پیشرفت هدف'),Text('$goal٪',style:const TextStyle(color:purple,fontWeight:FontWeight.bold))]),
            Slider(value:goal.toDouble(),min:0,max:100,divisions:100,onChanged:(v)=>setState(()=>goal=v.round()),activeColor:purple),
          ])),
          const SizedBox(height:18),
          const Center(child:Text('BAYRAM TASK  •  STUDY · PLAN · ACHIEVE',style:TextStyle(color:Colors.white30,fontSize:10,letterSpacing:1))),
        ]))),
      ])),
      bottomNavigationBar: NavigationBar(
        backgroundColor:const Color(0xFF151B2E), indicatorColor:purple.withOpacity(.2),
        selectedIndex:nav,onDestinationSelected:(i)=>setState(()=>nav=i),
        destinations:const [
          NavigationDestination(icon:Icon(Icons.home_outlined),label:'خانه'),
          NavigationDestination(icon:Icon(Icons.calendar_month),label:'برنامه'),
          NavigationDestination(icon:Icon(Icons.show_chart),label:'آمار'),
          NavigationDestination(icon:Icon(Icons.emoji_events_outlined),label:'هدف‌ها'),
        ]),
    ));
  }
  Widget _sectionTitle(String title,String tag)=>Row(children:[
    Expanded(child:Text(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800))),
    Text(tag,style:const TextStyle(color:purple,fontSize:9,letterSpacing:1.5,fontWeight:FontWeight.bold))
  ]);
  Widget _numberField(String label,TextEditingController c)=>TextField(controller:c,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:label,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14))));
}

Widget _numberField(String label,TextEditingController c)=>TextField(controller:c,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:label,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14))));

class _Logo3D extends StatelessWidget {
 const _Logo3D();
 @override Widget build(BuildContext context)=>Container(width:52,height:52,
  decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),
   gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFFBDA8FF),Color(0xFF6545D7),Color(0xFF30205F)]),
   boxShadow:[BoxShadow(color:purple.withOpacity(.45),blurRadius:18,offset:const Offset(0,7)),const BoxShadow(color:Colors.black54,blurRadius:5,offset:Offset(2,4))],
   border:Border.all(color:Colors.white24)),
  child:const Icon(Icons.school_rounded,color:Colors.white,size:29));
}

class _HeroCard extends StatelessWidget {
 final int done,total,accuracy;
 const _HeroCard({required this.done,required this.total,required this.accuracy});
 @override Widget build(BuildContext context)=>Container(
  padding:const EdgeInsets.all(18),decoration:BoxDecoration(
   borderRadius:BorderRadius.circular(26),
   gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF353064),Color(0xFF1C2340),Color(0xFF152A35)]),
   border:Border.all(color:Colors.white.withOpacity(.12)),
   boxShadow:[BoxShadow(color:purple.withOpacity(.18),blurRadius:24,offset:const Offset(0,12)),const BoxShadow(color:Colors.black54,blurRadius:12,offset:Offset(0,8))]),
  child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Text('امروز بدرخش! ✨',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900)),
   const SizedBox(height:5),const Text('هر قدم کوچک، یک موفقیت بزرگ است.',style:TextStyle(color:Colors.white60,fontSize:12)),
   const SizedBox(height:18),
   Row(children:[
    _stat('وظایف','$done/$total',Icons.task_alt,mint),
    _stat('دقت تست','$accuracy٪',Icons.bolt,Color(0xFF69C9FF)),
    _stat('هدف روز','${total==0?0:(done*100/total).round()}٪',Icons.track_changes,purple),
   ])
  ]));
 Widget _stat(String label,String value,IconData icon,Color color)=>Expanded(child:Container(
  margin:const EdgeInsets.only(left:5),padding:const EdgeInsets.symmetric(vertical:12,horizontal:8),
  decoration:BoxDecoration(color:Colors.black.withOpacity(.18),borderRadius:BorderRadius.circular(16),border:Border.all(color:Colors.white.withOpacity(.07))),
  child:Column(children:[Icon(icon,color:color,size:20),const SizedBox(height:7),Text(value,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18)),Text(label,style:const TextStyle(color:Colors.white54,fontSize:10))])));
}

class _GlassPanel extends StatelessWidget {
 final Widget child;
 const _GlassPanel({required this.child});
 @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(15),
  decoration:BoxDecoration(color:panel.withOpacity(.92),borderRadius:BorderRadius.circular(22),
   border:Border.all(color:Colors.white.withOpacity(.08)),
   boxShadow:[const BoxShadow(color:Colors.black38,blurRadius:16,offset:Offset(0,8)),BoxShadow(color:purple.withOpacity(.06),blurRadius:20)]),
  child:child);
}

class _SubjectTile extends StatelessWidget {
 final String name; final int minutes; final bool selected; final VoidCallback onTap;
 const _SubjectTile({required this.name,required this.minutes,required this.selected,required this.onTap});
 @override Widget build(BuildContext context){
  final colors={'ریاضی':const Color(0xFFAD91FF),'فیزیک':const Color(0xFF54C8FF),'زیست‌شناسی':mint,'شیمی':const Color(0xFFFFB66C)};
  final color=colors[name]??purple;
  final icons={'ریاضی':Icons.calculate_rounded,'فیزیک':Icons.hub_rounded,'زیست‌شناسی':Icons.biotech_rounded,'شیمی':Icons.science_rounded};
  return GestureDetector(onTap:onTap,child:Container(margin:const EdgeInsets.only(bottom:9),padding:const EdgeInsets.all(13),
   decoration:BoxDecoration(color:selected?const Color(0xFF292448):panel,borderRadius:BorderRadius.circular(19),
    border:Border.all(color:selected?purple.withOpacity(.7):Colors.white.withOpacity(.06)),
    boxShadow:selected?[BoxShadow(color:purple.withOpacity(.14),blurRadius:16,offset:const Offset(0,6))]:[]),
   child:Row(children:[
    Container(width:44,height:44,decoration:BoxDecoration(borderRadius:BorderRadius.circular(15),gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[color.withOpacity(.9),color.withOpacity(.25)]),boxShadow:[BoxShadow(color:color.withOpacity(.25),blurRadius:12,offset:const Offset(0,5))]),child:Icon(icons[name]??Icons.book,color:Colors.white)),
    const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(name,style:const TextStyle(fontWeight:FontWeight.bold)),Text('$minutes دقیقه مطالعه  •  انتخاب برای تایمر',style:const TextStyle(color:Colors.white54,fontSize:11))])),
    Icon(selected?Icons.radio_button_checked:Icons.circle_outlined,color:selected?purple:Colors.white30)
   ])));
 }
}

class _TimerCard extends StatelessWidget {
 final int remaining,total; final bool running; final String subject;
 final VoidCallback onStart,onPause,onReset;
 const _TimerCard({required this.remaining,required this.total,required this.running,required this.subject,required this.onStart,required this.onPause,required this.onReset});
 @override Widget build(BuildContext context){
  final m=(remaining~/60).toString().padLeft(2,'0'),s=(remaining%60).toString().padLeft(2,'0');
  return Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(
   borderRadius:BorderRadius.circular(26),gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF34295C),Color(0xFF1B1A38),Color(0xFF171D32)]),
   border:Border.all(color:purple.withOpacity(.35)),boxShadow:[BoxShadow(color:purple.withOpacity(.16),blurRadius:24,offset:const Offset(0,10))]),
   child:Column(children:[
    Text(subject,style:const TextStyle(color:Colors.white70)),
    const SizedBox(height:16),
    SizedBox(width:190,height:190,child:Stack(alignment:Alignment.center,children:[
      SizedBox.expand(child:CircularProgressIndicator(value:total==0?0:remaining/total,strokeWidth:9,backgroundColor:Colors.white10,valueColor:const AlwaysStoppedAnimation(purple),strokeCap:StrokeCap.round)),
      Column(mainAxisSize:MainAxisSize.min,children:[Text('$m:$s',style:const TextStyle(fontSize:43,fontWeight:FontWeight.w900,letterSpacing:2)),Text(running?'در حال تمرکز':'آماده شروع',style:const TextStyle(color:Colors.white54,fontSize:11))])
    ])),
    const SizedBox(height:18),
    Row(mainAxisAlignment:MainAxisAlignment.center,children:[
      FilledButton.icon(onPressed:onStart,icon:const Icon(Icons.play_arrow),label:const Text('شروع'),style:FilledButton.styleFrom(backgroundColor:mint,foregroundColor:bg)),
      const SizedBox(width:8),
      OutlinedButton.icon(onPressed:onPause,icon:const Icon(Icons.pause),label:const Text('توقف')),
      const SizedBox(width:8),
      IconButton(onPressed:onReset,icon:const Icon(Icons.refresh,color:purple))
    ])
   ]));
 }
}
