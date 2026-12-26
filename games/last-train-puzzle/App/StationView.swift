import SwiftUI
import UIKit

private extension Destination {
    var tint: Color { switch self { case .moon: Color(red:0.30,green:0.78,blue:1); case .star: Color(red:0.95,green:0.75,blue:0.21); case .sun: Color(red:1,green:0.40,blue:0.48) } }
}
private let ink = Color(red:0.035,green:0.060,blue:0.12)
private let panel = Color(red:0.09,green:0.14,blue:0.23)
private let teal = Color(red:0.38,green:0.95,blue:0.79)

struct StationView: View {
    @AppStorage("lastTrain.highScore.v1") private var best = 0
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var engine = GameEngine(seed: 1)
    @State private var playing = false
    @State private var lastTick = ContinuousClock().now
    @State private var feedback = ""
    @State private var feedbackColor = teal
    @State private var flashID = 0
    @State private var dispatchedRoute: Destination? = nil
    @State private var showInstructions = false
    private let timer = Timer.publish(every:0.05,on:.main,in:.common).autoconnect()
    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 730
            ZStack {
                backdrop
                VStack(spacing: compact ? 10 : 15) {
                    header
                    if playing { activeBoard(compact:compact) } else { homeBoard }
                    platformBoard(compact:compact)
                    if !playing { startButton } else { footer }
                }
                .padding(.horizontal,18).padding(.vertical,12)
                .frame(maxWidth:500).frame(maxWidth:.infinity,maxHeight:.infinity)
                if showInstructions { instructionsOverlay }
            }
        }
        .preferredColorScheme(.dark)
        .onReceive(timer){ _ in
            guard playing else {return}; advanceClock(); finishIfNeeded()
        }
        .onChange(of:phase){ _,newPhase in
            if newPhase == .active && playing { advanceClock();finishIfNeeded() }
        }
    }
    private var backdrop: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.13,green:0.22,blue:0.35),ink,.black],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
            Canvas { ctx,size in
                for i in 0..<10 {let x=size.width*CGFloat(i)/9;var path=Path();path.move(to:CGPoint(x:x,y:size.height*0.72));path.addLine(to:CGPoint(x:size.width/2+(x-size.width/2)*2,y:size.height));ctx.stroke(path,with:.color(.white.opacity(0.055)),lineWidth:1)}
                for i in 0..<6 {let y=size.height*0.72+CGFloat(i*i)*size.height*0.012; var p=Path();p.move(to:CGPoint(x:0,y:y));p.addLine(to:CGPoint(x:size.width,y:y));ctx.stroke(p,with:.color(.white.opacity(0.06)),lineWidth:1)}
            }.allowsHitTesting(false).ignoresSafeArea()
        }
    }
    private var header: some View {
        HStack(alignment:.center) {
            VStack(alignment:.leading,spacing:3) {
                HStack(spacing:6){Circle().fill(teal).frame(width:7,height:7);Text("L A S T   T R A I N").font(.system(size:10,weight:.heavy,design:.monospaced)).foregroundStyle(teal)}
                Text("終電パズル").font(.system(size:32,weight:.black,design:.rounded)).tracking(1)
            }
            Spacer()
            VStack(alignment:.trailing,spacing:4){Text("BEST").font(.caption2.bold()).tracking(2).foregroundStyle(.secondary);Text(best.formatted()).font(.system(size:22,weight:.heavy,design:.monospaced)).foregroundStyle(teal)}
            Button{showInstructions.toggle()}label:{Image(systemName:"questionmark.circle").font(.title2).foregroundStyle(.white.opacity(0.75)).padding(5)}.accessibilityLabel("遊び方")
        }
    }
    private var homeBoard: some View {
        VStack(spacing:9){
            HStack{Text(engine.isFinished ? "LAST TRAIN DEPARTED" : "23:59   /   終電案内").font(.system(size:12,weight:.bold,design:.monospaced)).tracking(1).foregroundStyle(teal);Spacer();Image(systemName:"train.side.front.car").foregroundStyle(teal)}
            if engine.isFinished {
                Text("出発しました！").font(.system(size:24,weight:.heavy));Text(engine.score.formatted()).font(.system(size:49,weight:.black,design:.rounded)).foregroundStyle(teal).contentTransition(.numericText())
                HStack{metric("乗車", "\(engine.dispatched)人");metric("最高コンボ", "\(engine.longestCombo)");metric("ミス", "\(engine.mistakes)")}
            } else {
                Text("30秒で、乗客を終電へ。").font(.system(size:25,weight:.heavy)).fixedSize(horizontal:false,vertical:true)
                Text("切符と同じマークのホームをタップ。\n連続正解でボーナス！ ミスは −2秒。") .font(.subheadline).foregroundStyle(.white.opacity(0.72)).multilineTextAlignment(.center).lineSpacing(4)
                HStack(spacing:12){ForEach(Destination.allCases,id:\.self){d in Image(systemName:d.symbol).font(.title2.weight(.heavy)).foregroundStyle(d.tint).frame(width:48,height:44).background(d.tint.opacity(0.12),in:RoundedRectangle(cornerRadius:12))}}
            }
        }.padding(17).frame(maxWidth:.infinity,maxHeight:.infinity).background(panel.opacity(0.95),in:RoundedRectangle(cornerRadius:24)).overlay(RoundedRectangle(cornerRadius:24).strokeBorder(.white.opacity(0.12)))
    }
    private func metric(_ label:String,_ value:String)->some View { VStack(spacing:5){Text(value).font(.system(.title2,design:.rounded).bold());Text(label).font(.caption2).foregroundStyle(.secondary)}.frame(maxWidth:.infinity) }
    private func activeBoard(compact:Bool)->some View {
        VStack(spacing:compact ? 8 : 12) {
            HStack{VStack(alignment:.leading,spacing:2){Text("SCORE").font(.caption2.bold()).tracking(2).foregroundStyle(.secondary);Text(engine.score.formatted()).font(.system(size:31,weight:.heavy,design:.monospaced)).contentTransition(.numericText()).foregroundStyle(.white)};Spacer();VStack(alignment:.trailing,spacing:2){Text("DEPARTURE").font(.caption2.bold()).tracking(2).foregroundStyle(.secondary);Text(String(format:"%04.1f",engine.remaining)).font(.system(size:31,weight:.black,design:.monospaced)).foregroundStyle(engine.remaining<8 ? .pink:teal).accessibilityLabel("残り\(Int(ceil(engine.remaining)))秒")}}
            GeometryReader { g in ZStack(alignment:.leading){Capsule().fill(.white.opacity(0.09));Capsule().fill(engine.remaining<8 ? Color.pink : teal).frame(width:g.size.width*engine.remaining/GameEngine.duration)} }.frame(height:7)
            HStack{Label("待ち列",systemImage:"person.2.fill").font(.caption.bold()).foregroundStyle(.secondary);Spacer();Text("\(engine.combo) COMBO").font(.system(size:12,weight:.heavy,design:.monospaced)).foregroundStyle(engine.combo>=5 ? .yellow:teal)}
            HStack(spacing:8){ForEach(Array(engine.queue.dropFirst())) { p in HStack(spacing:5){Image(systemName:p.destination.symbol).foregroundStyle(p.destination.tint);Text(p.destination.platform).font(.system(.caption,design:.monospaced).bold())}.frame(maxWidth:.infinity).padding(8).background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:9))}}
            if let next=engine.next { ticket(next).id(next.id).transition(.asymmetric(insertion:.move(edge:.trailing).combined(with:.opacity),removal:.move(edge:.leading).combined(with:.opacity))) }
            Text(feedback.isEmpty ? "同じマークのホームへ！":feedback).font(.system(size:13,weight:.bold,design:.rounded)).foregroundStyle(feedback.isEmpty ? .secondary:feedbackColor).frame(height:19)
        }.padding(14).frame(maxWidth:.infinity,maxHeight:.infinity).background(panel.opacity(0.95),in:RoundedRectangle(cornerRadius:24)).overlay(RoundedRectangle(cornerRadius:24).strokeBorder(.white.opacity(0.12)))
    }
    private func ticket(_ p:Passenger)->some View {
        HStack(spacing:12){
            ZStack { Circle().fill(p.destination.tint.opacity(0.17)).frame(width:58,height:58);Image(systemName:"person.crop.circle.fill").font(.system(size:44)).foregroundStyle(p.destination.tint) }
            VStack(alignment:.leading,spacing:3){Text("きっぷ / DESTINATION").font(.system(size:10,weight:.black,design:.monospaced)).foregroundStyle(ink.opacity(0.65));Text(p.destination.name).font(.system(size:24,weight:.heavy,design:.rounded)).foregroundStyle(ink);Text("終電 • 片道").font(.caption2).foregroundStyle(ink.opacity(0.7))};Spacer()
            Image(systemName:p.destination.symbol).font(.system(size:31,weight:.black)).foregroundStyle(ink).padding(.trailing,3)
        }.padding(13).background(p.destination.tint,in:RoundedRectangle(cornerRadius:18)).overlay(alignment:.trailing){Rectangle().fill(ink.opacity(0.12)).frame(width:1).padding(.vertical,6).padding(.trailing,52)}.accessibilityElement(children:.combine).accessibilityLabel("次の乗客、\(p.destination.name)、\(p.destination.platform)番ホーム")
    }
    private func platformBoard(compact:Bool)->some View {
        VStack(alignment:.leading,spacing:7) {
            HStack{Text("P L A T F O R M S").font(.system(size:11,weight:.black,design:.monospaced)).foregroundStyle(.white.opacity(0.65));Spacer();Text(playing ? "行先をタップ" : "3つのホーム").font(.caption2.bold()).foregroundStyle(.secondary)}
            HStack(spacing:9){ForEach(Destination.allCases,id:\.self){d in
                Button{send(d)}label:{ VStack(spacing:5){HStack{Text(d.platform).font(.system(size:12,weight:.heavy,design:.monospaced));Spacer();Image(systemName:d.symbol).font(.system(size:17,weight:.black))}.foregroundStyle(d.tint)
                    TrainIcon(tint:d.tint).frame(height:compact ? 48 : 66).offset(x:dispatchedRoute==d ? 3:0).scaleEffect(dispatchedRoute==d ? 1.03:1)
                    Text(d.name).font(.system(size:16,weight:.bold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(.white)
                    Text("乗車").font(.caption2.bold()).foregroundStyle(d.tint)
                }.padding(10).frame(maxWidth:.infinity).background(panel,in:RoundedRectangle(cornerRadius:16)).overlay(RoundedRectangle(cornerRadius:16).strokeBorder(d.tint.opacity(dispatchedRoute==d ? 1:0.5),lineWidth:dispatchedRoute==d ? 3:1))}
                .buttonStyle(.plain).disabled(!playing).accessibilityLabel("\(d.platform)番ホーム、\(d.name)")
            }}
        }
    }
    private var startButton:some View { Button{start()}label:{HStack{Spacer();Image(systemName:engine.isFinished ? "arrow.clockwise":"play.fill");Text(engine.isFinished ? "もう一度、終電へ":"発車ベルを鳴らす").font(.headline.weight(.heavy));Spacer();Image(systemName:"chevron.right").font(.caption.bold())}.padding(16).foregroundStyle(ink).background(teal,in:RoundedRectangle(cornerRadius:17))}.buttonStyle(.plain) }
    private var footer:some View { HStack{Label("\(engine.dispatched)人 乗車済み",systemImage:"person.fill.checkmark");Spacer();Label("ミス \(engine.mistakes)",systemImage:"exclamationmark.circle")}.font(.caption.bold()).foregroundStyle(.secondary).padding(.bottom,5) }
    private var instructionsOverlay:some View { ZStack{Color.black.opacity(0.68).ignoresSafeArea().onTapGesture{showInstructions=false};VStack(spacing:15){Text("30秒の運転指令").font(.title2.bold());Text("切符の色とマークを見て、同じホームへ。正解で100点＋コンボ、間違いで2秒減少。タイマーは説明中も止まりません。ベストスコアに挑戦！").multilineTextAlignment(.center).foregroundStyle(.secondary);Button("わかった！"){showInstructions=false}.buttonStyle(.borderedProminent).tint(teal).foregroundStyle(ink)}.padding(24).background(panel,in:RoundedRectangle(cornerRadius:24)).padding(30)} }
    private func start(){ engine=GameEngine(seed:UInt64.random(in:1...UInt64.max));feedback="";dispatchedRoute=nil;flashID += 1;lastTick=ContinuousClock().now;playing=true;UIImpactFeedbackGenerator(style:.medium).impactOccurred() }
    private func advanceClock(){ let now=ContinuousClock().now;let delta=lastTick.duration(to:now).components;lastTick=now;engine.advance(by:Double(delta.seconds)+Double(delta.attoseconds)/1e18) }
    private func finishIfNeeded(){guard engine.isFinished,playing else{return};playing=false;best=max(best,engine.score);dispatchedRoute=nil;UINotificationFeedbackGenerator().notificationOccurred(.success)}
    private func send(_ d:Destination){guard playing else{return};advanceClock();let result:DispatchResult=withAnimation(reduceMotion ? nil:.spring(response:0.28,dampingFraction:0.8)){engine.dispatch(to:d)};flashID+=1;let id=flashID
        switch result {case let .correct(points,combo):feedback="+\(points)  \(combo>=5 ? "連続乗車！" : "乗車完了！")";feedbackColor=d.tint;dispatchedRoute=d;UIImpactFeedbackGenerator(style:.light).impactOccurred();case .wrong:feedback="違うホーム！ −2秒";feedbackColor = .pink;dispatchedRoute=nil;UINotificationFeedbackGenerator().notificationOccurred(.error);case .ignored:break}
        finishIfNeeded();DispatchQueue.main.asyncAfter(deadline:.now()+0.32){if id==flashID{withAnimation(reduceMotion ? nil:.easeOut(duration:0.18)){dispatchedRoute=nil}}}
    }
}
private struct TrainIcon:View{let tint:Color;var body:some View{Canvas{ctx,size in let w=size.width,h=size.height;let body=Path(roundedRect:CGRect(x:w*0.18,y:h*0.02,width:w*0.64,height:h*0.82),cornerRadius:12);ctx.fill(body,with:.color(tint));ctx.fill(Path(roundedRect:CGRect(x:w*0.26,y:h*0.14,width:w*0.48,height:h*0.27),cornerRadius:5),with:.color(ink));for n in [0.30,0.60]{ctx.fill(Path(ellipseIn:CGRect(x:w*n,y:h*0.61,width:w*0.10,height:w*0.10)),with:.color(.white))};var rails=Path();rails.move(to:CGPoint(x:w*0.30,y:h*0.86));rails.addLine(to:CGPoint(x:w*0.18,y:h));rails.move(to:CGPoint(x:w*0.70,y:h*0.86));rails.addLine(to:CGPoint(x:w*0.82,y:h));ctx.stroke(rails,with:.color(.white.opacity(0.4)),lineWidth:2)}}}
