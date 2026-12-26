import SwiftUI
import UIKit
import Combine

private let ink=Color(red:0.025,green:0.040,blue:0.075)
private let panel=Color(red:0.08,green:0.13,blue:0.20)
private let mint=Color(red:0.36,green:0.96,blue:0.78)
private let warm=Color(red:1,green:0.81,blue:0.39)
private extension Service {
    var tint:Color{switch self{case .yamanoteOuter,.yamanoteInner:Color(red:0.60,green:0.85,blue:0.40);case .saikyoLocal:Color(red:0.32,green:0.83,blue:0.69);case .shonanNorth,.shonanSouth:Color(red:1,green:0.56,blue:0.29);case .sobuEast:Color(red:0.99,green:0.82,blue:0.32)}}
    var shortLine:String{self == .shonanNorth || self == .shonanSouth ? "湘南新宿\nライン":self == .sobuEast ? "中央・総武\n各駅停車":line}
    var stopHint:String{switch self{case .yamanoteOuter:"高田馬場・池袋";case .yamanoteInner:"渋谷・品川";case .saikyoLocal:"池袋・赤羽\n武蔵浦和・大宮";case .shonanNorth:"池袋・赤羽・大宮";case .shonanSouth:"渋谷・武蔵小杉・横浜";case .sobuEast:"御茶ノ水・秋葉原"}}
}
struct StationView:View {
    @AppStorage("lastTrain.liveStation.best.v3") private var best=0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @State private var engine=GameEngine(seed:42)
    @State private var playing=false
    @State private var lastTick=ContinuousClock().now
    @State private var selected:Int?=nil
    @State private var dragging:Int?=nil
    @State private var dragPoint:CGPoint?=nil
    @State private var dragOffset:CGSize = .zero
    @State private var dragBubbleOffset:CGSize = .zero
    @State private var hoveredTrain:Int?=nil
    @State private var message=""
    @State private var messageColor=mint
    @State private var instructions=false
    @State private var lastSeenEvent:Int?=nil
    private let timer=Timer.publish(every:0.04,on:.main,in:.common).autoconnect()
    var body:some View {
        GeometryReader{g in
            ZStack {
                LinearGradient(colors:[Color(red:0.12,green:0.22,blue:0.34),ink,.black],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
                VStack(spacing:9){header;if playing{dashboard;yard.frame(maxHeight:.infinity);messageBar}else{intro.frame(maxHeight:.infinity);startButton};footer}
                    .padding(.horizontal,12).padding(.vertical,7).frame(maxWidth:510).frame(maxWidth:.infinity,maxHeight:.infinity)
                if instructions{helpOverlay}
            }
        }.preferredColorScheme(.dark)
        .onReceive(timer){_ in guard playing else{return};advanceClock();reactToEvents();finishIfNeeded()}
        .onAppear {
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-run") && !playing { start(seed:42) }
#endif
        }
        .onChange(of:phase){_,p in if p == .active && playing {advanceClock();reactToEvents();finishIfNeeded()} else if p != .active {cancelDrag()}}
    }
    private var header:some View{HStack(alignment:.center){VStack(alignment:.leading,spacing:2){HStack(spacing:5){Circle().fill(mint).frame(width:6,height:6);Text("S H I N J U K U   •   LAST TRAIN").font(.system(size:10,weight:.heavy,design:.monospaced)).foregroundStyle(mint)};Text("終電パズル").font(.system(size:29,weight:.black,design:.rounded))};Spacer();VStack(alignment:.trailing,spacing:0){Text("BEST").font(.system(size:10,weight:.heavy,design:.monospaced)).foregroundStyle(.secondary);Text(best.formatted()).font(.system(size:22,weight:.heavy,design:.monospaced)).foregroundStyle(mint)};Button{instructions=true}label:{Image(systemName:"questionmark.circle").font(.title2).padding(4).foregroundStyle(.white.opacity(0.8))}.accessibilityLabel("遊び方")}}
    private var dashboard:some View{VStack(spacing:6){HStack{VStack(alignment:.leading,spacing:1){Text("SCORE").font(.system(size:10,weight:.heavy,design:.monospaced)).foregroundStyle(.secondary);Text(engine.score.formatted()).font(.system(size:24,weight:.black,design:.monospaced)).contentTransition(.numericText()).accessibilityIdentifier("score")};Spacer();VStack(spacing:1){Text("\(engine.combo) COMBO").font(.system(size:15,weight:.black,design:.monospaced)).foregroundStyle(engine.combo>=4 ? warm:mint);Text("救出 \(engine.guided)人").font(.caption2.bold()).foregroundStyle(.secondary)};Spacer();VStack(alignment:.trailing,spacing:1){Text("終電まで").font(.caption2.bold()).foregroundStyle(.secondary);Text(String(format:"%04.1f",engine.remaining)).font(.system(size:28,weight:.black,design:.monospaced)).foregroundStyle(engine.remaining<8 ? .pink:mint).accessibilityLabel("残り\(Int(ceil(engine.remaining)))秒")}}
        GeometryReader{g in ZStack(alignment:.leading){Capsule().fill(.white.opacity(0.10));Capsule().fill(engine.remaining<8 ? Color.pink:mint).frame(width:g.size.width*engine.remaining/30)}}.frame(height:5)
    }.padding(10).background(panel,in:RoundedRectangle(cornerRadius:13)).overlay(RoundedRectangle(cornerRadius:13).strokeBorder(.white.opacity(0.08)))}
    private var intro:some View{VStack(spacing:14){
        if engine.isFinished{
            Text("発車完了").font(.system(size:14,weight:.heavy,design:.monospaced)).foregroundStyle(mint).tracking(3)
            Text("\(engine.score.formatted()) 点").font(.system(size:46,weight:.black,design:.rounded)).foregroundStyle(mint)
            HStack{endStat("案内成功",engine.guided);endStat("自動乗車",engine.automatic);endStat("乗り違い",engine.wrong);endStat("乗り遅れ",engine.missed)}
            Text("最高 \(engine.longestCombo) COMBO").font(.title3.bold()).foregroundStyle(warm)
        }else{
            HStack{Text("23:59 / 新宿駅").font(.system(size:14,weight:.heavy,design:.monospaced)).foregroundStyle(mint);Spacer();Text("架空・駅モデル").font(.caption2.bold()).foregroundStyle(.secondary)}
            Text("終電まで、あと30秒。").font(.system(size:26,weight:.heavy,design:.rounded)).multilineTextAlignment(.center)
            Text("行き先が曖昧な乗客たちが\n間違った列車に走っていく！").font(.subheadline.bold()).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center)
            HStack(spacing:14){VStack(spacing:2){Bubble(text:"埼玉方面？",tint:.white);StickFigure(tint:warm,phase:0.2,expression:.worried).frame(width:52,height:70)};Image(systemName:"arrow.right").font(.title2.bold()).foregroundStyle(mint);VStack(spacing:2){Bubble(text:"大宮へ！",tint:mint);StickFigure(tint:mint,phase:0.3,expression:.happy).frame(width:52,height:70)}}.padding(.vertical,5)
            HStack(spacing:8){ForEach([Service.yamanoteOuter,.saikyoLocal,.shonanSouth,.sobuEast],id:\.self){s in TrainFront(tint:s.tint,open:true).frame(width:58,height:47)}}
            VStack(alignment:.leading,spacing:8){Label("乗客をタップ → 正しい列車をタップ",systemImage:"hand.tap.fill");Label("触ると停止。後ろへ戻しても、離すとそこから走る",systemImage:"hand.draw.fill");Label("近づくと正しいホームの色と記号が出る",systemImage:"lightbulb.fill");Label("発車・満員に注意。放置で自動乗車！",systemImage:"clock.badge.exclamationmark")}.font(.system(size:13,weight:.semibold)).foregroundStyle(.white.opacity(0.8))
        }
    }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).background(panel.opacity(0.94),in:RoundedRectangle(cornerRadius:20)).overlay(RoundedRectangle(cornerRadius:20).strokeBorder(.white.opacity(0.13)))}
    private func endStat(_ text:String,_ n:Int)->some View{VStack(spacing:4){Text("\(n)").font(.title2.bold());Text(text).font(.system(size:10,weight:.semibold)).foregroundStyle(.secondary)}.frame(maxWidth:.infinity)}
    private var startButton:some View{Button{start()}label:{HStack{Spacer();Image(systemName:engine.isFinished ? "arrow.clockwise":"play.fill");Text(engine.isFinished ? "もう一度、案内する":"案内を始める").font(.headline.bold());Spacer()}.padding(16).foregroundStyle(ink).background(mint,in:RoundedRectangle(cornerRadius:15))}.buttonStyle(.plain).accessibilityIdentifier("start-game")}
    private var footer:some View{Text("ゲーム用の架空ホーム・発車時刻・定員 ／ 実際の乗換案内ではありません").font(.system(size:9,weight:.medium)).foregroundStyle(.white.opacity(0.45)).multilineTextAlignment(.center)}
    private let trainHeight:CGFloat=190
    private var yard:some View{GeometryReader{g in
        let w=g.size.width,h=g.size.height,lane=w/4
        ZStack(alignment:.topLeading){
            RoundedRectangle(cornerRadius:18).fill(Color(red:0.06,green:0.10,blue:0.15))
            Canvas{ctx,size in
                for i in 0..<4{let x=lane*(CGFloat(i)+0.5);var rails=Path();rails.move(to:CGPoint(x:x-12,y:90));rails.addLine(to:CGPoint(x:x-12,y:trainHeight+14));rails.move(to:CGPoint(x:x+12,y:90));rails.addLine(to:CGPoint(x:x+12,y:trainHeight+14));ctx.stroke(rails,with:.color(.white.opacity(0.13)),lineWidth:2);var route=Path();route.move(to:CGPoint(x:x,y:trainHeight+9));route.addLine(to:CGPoint(x:x,y:size.height-15));ctx.stroke(route,with:.color(.white.opacity(0.055)),style:StrokeStyle(lineWidth:1,dash:[5,7]))}
                var border=Path();border.move(to:CGPoint(x:0,y:trainHeight+7));border.addLine(to:CGPoint(x:size.width,y:trainHeight+7));ctx.stroke(border,with:.color(warm.opacity(0.75)),style:StrokeStyle(lineWidth:3,dash:[8,5]))
                for i in 0..<6{let y=trainHeight+CGFloat(i+1)*(size.height-trainHeight)/6;var p=Path();p.move(to:CGPoint(x:0,y:y));p.addLine(to:CGPoint(x:size.width,y:y));ctx.stroke(p,with:.color(.white.opacity(0.035)),lineWidth:1)}
            }.allowsHitTesting(false)
            HStack(spacing:5){ForEach(engine.trains){t in Button{chooseTrain(t.id)}label:{trainCard(t)}.buttonStyle(.plain).accessibilityIdentifier("train-\(t.id)").accessibilityLabel("\(t.service.line)、\(t.service.direction)、\(t.service.stopHint)、残り\(t.seatsLeft)席")}}.padding(.horizontal,4).padding(.top,5).frame(height:trainHeight,alignment:.top)
            Text("← ここに乗客を誘導 →").font(.system(size:10,weight:.heavy,design:.monospaced)).foregroundStyle(warm).padding(.horizontal,5).background(ink).position(x:w/2,y:trainHeight+8)
            let offsets=bubbleOffsets(w,h)
            ForEach(engine.passengers){p in
                let pos=dragging==p.id ? (dragPoint ?? screen(p.position,w,h)):screen(p.position,w,h)
                let offset=dragging==p.id ? dragBubbleOffset:(offsets[p.id] ?? CGSize(width:0,height:-40))
                let gesture=riderGesture(p,w,h,offset:offset)
                let priority=dragging==p.id ? 80.0:selected==p.id ? 70.0:Double(p.id%12)+1
                Path{path in path.move(to:CGPoint(x:pos.x,y:pos.y-19));path.addLine(to:CGPoint(x:pos.x+offset.width,y:pos.y+offset.height+20))}.stroke(.white.opacity(0.45),lineWidth:1.4).allowsHitTesting(false).zIndex(priority)
                riderBody(p).position(pos).gesture(gesture).zIndex(priority+0.2).accessibilityElement(children:.ignore).accessibilityIdentifier("body-\(p.id)").accessibilityLabel("乗客の位置").accessibilityHidden(!isUITest)
                riderBubble(p).position(x:pos.x+offset.width,y:pos.y+offset.height).gesture(gesture)
                    .animation(dragging==p.id ? nil:.easeOut(duration:0.12),value:offset)
                    .zIndex(100+priority)
                    .accessibilityElement(children:.ignore).accessibilityLabel(accessibilityHint(p)).accessibilityAddTraits(.isButton).accessibilityIdentifier("rider-\(p.id)").accessibilityValue(selected==p.id ? "選択中":"未選択").accessibilityAction{select(p.id)}
            }
            ForEach(engine.events.filter{engine.elapsed-$0.time<0.7}){e in let q=min(1,max(0,(engine.elapsed-e.time)/0.7));let from=screen(e.passenger.position,w,h);let to=CGPoint(x:lane*(CGFloat(e.platform)+0.5),y:trainHeight-22);let happy:Bool={switch e.result{case .guided,.automatic:return true;default:return false}}();let chosen=CGPoint(x:from.x+(to.x-from.x)*q,y:from.y+(to.y-from.y)*q);VStack(spacing:0){Text(happy ? "安心！":"あっ！").font(.system(size:11,weight:.heavy)).foregroundStyle(happy ? mint:.pink);StickFigure(tint:happy ? mint:.pink,phase:0.2,expression:happy ? .happy:.worried).frame(width:37,height:46)}.position(reduceMotion ? to:chosen).opacity(1-q).allowsHitTesting(false).zIndex(60)}
            Text("案内待ち  \(engine.passengers.count)人").font(.system(size:10,weight:.bold,design:.monospaced)).foregroundStyle(.secondary).position(x:w/2,y:h-8).allowsHitTesting(false)
        }.coordinateSpace(name:"yard").clipShape(RoundedRectangle(cornerRadius:18)).overlay(RoundedRectangle(cornerRadius:18).strokeBorder(.white.opacity(0.10)))
    }}
    private func trainCard(_ t:Train)->some View{let color=t.service.tint;let remain=max(0,t.departsAt-engine.elapsed);let full=t.seatsLeft==0;return VStack(spacing:3){HStack(spacing:0){Text(["A","B","C","D"][t.id]).font(.system(size:11,weight:.black,design:.monospaced)).foregroundStyle(ink).frame(width:19,height:18).background(color,in:RoundedRectangle(cornerRadius:4));Spacer();Text(t.isBoarding ? "\(Int(ceil(remain)))s":"発車").font(.system(size:12,weight:.heavy,design:.monospaced)).foregroundStyle(remain<3 ? .pink:color)}
        Text(t.service.shortLine).font(.system(size:11,weight:.black)).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center).frame(height:27)
        Text(t.service.direction).font(.system(size:10,weight:.bold)).foregroundStyle(color).lineLimit(2).minimumScaleFactor(0.64).frame(height:22)
        TrainFront(tint:color,open:t.isBoarding && !full).frame(height:41).opacity(t.isBoarding ? 1:0.35)
        Text(t.service.stopHint).font(.system(size:9,weight:.semibold)).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.78)).frame(height:21)
        HStack(spacing:3){ForEach(0..<t.capacity,id:\.self){i in Circle().fill(i<t.boarded ? color:Color.white.opacity(0.16)).frame(width:6,height:6)}}
        Text(t.isBoarding ? full ? "満員":"空き\(t.seatsLeft)":"入替中").font(.system(size:10,weight:.heavy)).foregroundStyle(full ? .pink:t.isBoarding ? color:.secondary)
    }.padding(.horizontal,4).padding(.vertical,5).frame(maxWidth:.infinity).background(panel,in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).strokeBorder(hoveredTrain==t.id ? .white:selected==nil ? color.opacity(0.35):color.opacity(0.85),lineWidth:hoveredTrain==t.id ? 4:selected==nil ? 1:2))}
    private var isUITest:Bool{
#if DEBUG
        ProcessInfo.processInfo.arguments.contains("--ui-test")
#else
        false
#endif
    }
    private var topInset:CGFloat{trainHeight+66}
    private func screen(_ p:WorldPoint,_ w:CGFloat,_ h:CGFloat)->CGPoint{
        let bottom=max(topInset+1,h-57)
        return CGPoint(x:w*CGFloat(p.x),y:topInset+(bottom-topInset)*CGFloat(p.y))
    }
    private func world(_ p:CGPoint,_ w:CGFloat,_ h:CGFloat)->WorldPoint{
        let edge=min(CGFloat(27),w/2-1),bottom=max(topInset+1,h-57)
        return WorldPoint(x:Double(max(edge,min(w-edge,p.x))/max(1,w)),y:Double((p.y-topInset)/(bottom-topInset)))
    }
    /// Only bubbles can slide, with an animated offset. The runner's world position is never rearranged.
    private func bubbleOffsets(_ w:CGFloat,_ h:CGFloat)->[Int:CGSize]{
        var placed:[CGPoint]=[],result:[Int:CGSize]=[:]
        let bodies=engine.passengers.map{screen($0.position,w,h)}
        let riders=engine.passengers.sorted{a,b in if (a.id==selected) != (b.id==selected){return a.id==selected};return a.id<b.id}
        for p in riders {
            let body=screen(p.position,w,h),preferred=CGPoint(x:body.x,y:body.y-58)
            let edge=min(CGFloat(71),w/2-4),top=trainHeight+32,bottom=max(top,h-74)
            let clamp:(CGPoint)->CGPoint={v in CGPoint(x:max(edge,min(w-edge,v.x)),y:max(top,min(bottom,v.y)))}
            let candidates=([CGFloat(0),-52,52,-104,104]).flatMap{dx in [CGFloat(0),-38,38,-76,76,-114,114].map{dy in clamp(CGPoint(x:preferred.x+dx,y:preferred.y+dy))}}
            let clearBubbles=candidates.filter{c in !placed.contains{abs($0.x-c.x)<146 && abs($0.y-c.y)<65}}
            let clearBodies=clearBubbles.filter{c in !bodies.contains{abs($0.x-c.x)<103 && abs($0.y-c.y)<63}}
            // Prioritize legible, tappable labels; if the yard is crowded, keep bubbles separate even over a body.
            let pool=clearBodies.isEmpty ? clearBubbles:clearBodies
            let choice=pool.min{a,b in hypot(a.x-preferred.x,a.y-preferred.y)<hypot(b.x-preferred.x,b.y-preferred.y)} ?? clamp(preferred)
            placed.append(choice);result[p.id]=CGSize(width:choice.x-body.x,height:choice.y-body.y)
        }
        return result
    }
    private func riderGesture(_ p:Passenger,_ w:CGFloat,_ h:CGFloat,offset:CGSize)->some Gesture{
        DragGesture(minimumDistance:0,coordinateSpace:.named("yard"))
            .onChanged{value in
                if dragging != p.id {
                    guard dragging==nil else{return}
                    advanceClock();guard engine.hold(id:p.id),let current=engine.passenger(p.id) else{return}
                    let at=screen(current.position,w,h)
                    dragOffset=CGSize(width:at.x-value.startLocation.x,height:at.y-value.startLocation.y)
                    dragBubbleOffset=offset;selected=p.id;dragging=p.id;dragPoint=at
                    message="停止中：離すと、その場所から走る";messageColor=mint
                }
                guard dragging==p.id else{return}
                let wanted=CGPoint(x:value.location.x+dragOffset.width,y:value.location.y+dragOffset.height)
                let wp=world(wanted,w,h);_ = engine.drag(id:p.id,to:wp)
                dragPoint=screen(wp,w,h)
                hoveredTrain=value.location.y<trainHeight && value.location.x>=0 && value.location.x<w ? min(3,Int(value.location.x/(w/4))):nil
            }.onEnded{value in
                guard dragging==p.id else{return}
                advanceClock()
                let wanted=CGPoint(x:value.location.x+dragOffset.width,y:value.location.y+dragOffset.height),wp=world(wanted,w,h)
                let moved=hypot(value.translation.width,value.translation.height)>7
                dragging=nil;dragPoint=nil;hoveredTrain=nil
                if moved && value.location.y<trainHeight && value.location.x>=0 && value.location.x<w {
                    // Board using the current train, never an earlier captured destination.
                    _ = engine.drag(id:p.id,to:wp);guide(p.id,min(3,Int(value.location.x/(w/4))))
                    if engine.passenger(p.id)?.isHeld==true {_ = engine.release(id:p.id,at:wp)}
                } else {
                    _ = engine.release(id:p.id,at:wp)
                    if moved {selected=engine.passenger(p.id)==nil ? nil:p.id;message="ここから再出発！";messageColor=mint}else{select(p.id)}
                }
                reactToEvents();finishIfNeeded()
            }
    }
    private func cancelDrag(){if let id=dragging,let p=engine.passenger(id){_ = engine.release(id:id,at:p.position)};dragging=nil;dragPoint=nil;hoveredTrain=nil}
    private func selectNext(){guard !engine.passengers.isEmpty else{return};let ids=engine.passengers.map(\.id);let index=selected.flatMap{ids.firstIndex(of:$0)};select(ids[(index.map{$0+1} ?? 0)%ids.count])}
    private func accessibilityHint(_ p:Passenger)->String{let hints=engine.hintPlatforms(for:p.id);let routes=hints.map{$0.isEmpty ? "正しい空席なし":$0.map{["A","B","C","D"][$0]+"ホーム"}.joined(separator:"、")} ?? "";return "乗客、\(p.hint(at:engine.elapsed))、\(p.isHeld ? "停止中":"走行中")、\(routes)"}
    private func riderBody(_ p:Passenger)->some View{
        let color:Color=selected==p.id ? mint:p.position.y<0.20 ? .pink:.white
        return VStack(spacing:2){StickFigure(tint:color,phase:reduceMotion || p.isHeld ? 0.5:engine.elapsed*10+Double(p.id),expression:.worried).frame(width:42,height:49);Capsule().fill(color.opacity(0.75)).frame(width:50*CGFloat(max(0,p.position.y)),height:3).frame(width:50,alignment:.leading)}.padding(5).background(selected==p.id ? mint.opacity(0.13):.clear,in:RoundedRectangle(cornerRadius:13)).contentShape(Rectangle())
    }
    private func riderBubble(_ p:Passenger)->some View{
        let hints=engine.hintPlatforms(for:p.id),revealed=p.isRevealed(at:engine.elapsed)
        let color:Color=selected==p.id ? mint:revealed ? .white:warm
        return VStack(spacing:3){
            Text(p.hint(at:engine.elapsed)).font(.system(size:17,weight:.black,design:.rounded)).lineLimit(1).minimumScaleFactor(0.73).foregroundStyle(ink)
            if let hints {
                if hints.isEmpty{Text("空席待ち").foregroundStyle(.white).font(.system(size:12,weight:.heavy)).padding(.horizontal,8).padding(.vertical,3).background(.red.opacity(0.85),in:Capsule())}
                else {HStack(spacing:4){Text("正解").font(.system(size:11,weight:.heavy)).foregroundStyle(ink);ForEach(hints,id:\.self){i in Text(["A","B","C","D"][i]).font(.system(size:13,weight:.black,design:.monospaced)).foregroundStyle(ink).frame(width:25,height:21).background(engine.trains[i].service.tint,in:RoundedRectangle(cornerRadius:5)).overlay(RoundedRectangle(cornerRadius:5).strokeBorder(ink.opacity(0.55)))}}}
            }else if p.isHeld{Text("停止中").font(.system(size:12,weight:.bold)).foregroundStyle(ink)}
        }.padding(.horizontal,8).padding(.vertical,6).frame(minWidth:108,maxWidth:140).background(color,in:RoundedRectangle(cornerRadius:11)).overlay(RoundedRectangle(cornerRadius:11).strokeBorder(selected==p.id ? mint:ink.opacity(0.3),lineWidth:2)).shadow(color:.black.opacity(0.35),radius:4,y:2).contentShape(Rectangle())
    }
    private var messageBar:some View{HStack(spacing:7){Circle().fill(messageColor).frame(width:7,height:7);Text(message.isEmpty ? (selected==nil ? "乗客をタップして行き先を選ぼう":"案内先の列車をタップ！"):message).font(.system(size:12,weight:.heavy)).foregroundStyle(messageColor).lineLimit(2);Spacer();Button("次の乗客"){selectNext()}.font(.system(size:10,weight:.bold)).foregroundStyle(warm).accessibilityLabel("次の乗客を選択");Text("誤\(engine.wrong) / 遅\(engine.missed)").font(.caption2.bold()).foregroundStyle(.secondary)}.padding(9).background(panel,in:RoundedRectangle(cornerRadius:10))}
    private var helpOverlay:some View{ZStack{Color.black.opacity(0.7).ignoresSafeArea().onTapGesture{instructions=false};VStack(spacing:12){Text("駅員チャレンジ！").font(.title2.bold());Text("行先がまだ不明な乗客は、近づくと本当の駅名が出ます。乗客をタップしてから列車をタップ、またはドラッグ。触れている間、その人だけ止まります。後ろに戻して離しても、そこから走り直します。近づくと正しいホームの記号と色が出ます。複数の正しい列車もあります。ゲームでは近い方向と表示対象駅のみを正解とします。混雑時は「次の乗客」でも選べます。空席と発車秒数に注意。放置すると自動で走り込むため、誤乗・乗り遅れも。説明中もタイマーは進みます。").font(.subheadline).foregroundStyle(.secondary);Button("わかった！"){instructions=false}.buttonStyle(.borderedProminent).tint(mint).foregroundStyle(ink)}.padding(24).background(panel,in:RoundedRectangle(cornerRadius:20)).padding(26)}}
    private func start(seed:UInt64?=nil){engine=GameEngine(seed:seed ?? (isUITest ? 42:UInt64.random(in:1...UInt64.max)));lastTick=ContinuousClock().now;selected=nil;dragging=nil;dragPoint=nil;hoveredTrain=nil;lastSeenEvent=nil;message="まず乗客をタップ！";messageColor=mint;playing=true;UIImpactFeedbackGenerator(style:.medium).impactOccurred()}
    private func advanceClock(){let now=ContinuousClock().now;let delta=lastTick.duration(to:now).components;lastTick=now;engine.advance(by:Double(delta.seconds)+Double(delta.attoseconds)/1e18)}
    private func finishIfNeeded(){guard engine.isFinished,playing else{return};playing=false;best=max(best,engine.score);selected=nil;dragging=nil;dragPoint=nil;hoveredTrain=nil;UINotificationFeedbackGenerator().notificationOccurred(.success)}
    private func select(_ id:Int){guard playing,engine.passenger(id) != nil else{return};selected=id;message="選択：\(engine.passenger(id)?.hint(at:engine.elapsed) ?? "行先を確認")";messageColor=mint;UISelectionFeedbackGenerator().selectionChanged()}
    private func chooseTrain(_ id:Int){guard let p=selected else{message="先に乗客をタップ！";messageColor=warm;return};guide(p,id)}
    private func guide(_ id:Int,_ platform:Int){guard playing else{return};advanceClock();let result=engine.guide(id:id,to:platform);if result == .blocked {message="満員・発車中！別の列車へ";messageColor=warm;UINotificationFeedbackGenerator().notificationOccurred(.warning)}else if result == .ignored {message="乗客はもう移動しました";messageColor=warm;selected=nil}else{selected=nil;reactToEvents()};finishIfNeeded()}
    private func reactToEvents(){if let id=selected,engine.passenger(id)==nil{selected=nil};if let id=dragging,engine.passenger(id)==nil{dragging=nil;dragPoint=nil;hoveredTrain=nil};guard let e=engine.events.last,e.id != lastSeenEvent else{return};lastSeenEvent=e.id;if selected==e.passenger.id{selected=nil;dragging=nil;dragPoint=nil};switch e.result {case let .guided(points,early):message="安心！ +\(points) \(early ? "先読み！":"救出！")";messageColor=mint;UIImpactFeedbackGenerator(style:.light).impactOccurred();case .automatic:message="自力で正解 +25";messageColor=warm;case .wrong:message="乗り違い！ −50";messageColor = .pink;UINotificationFeedbackGenerator().notificationOccurred(.error);case .missed:message="乗り遅れ… −20";messageColor = .pink;case .blocked,.ignored:break}}
}
private struct Bubble:View{let text:String;let tint:Color;var body:some View{Text(text).font(.system(size:11,weight:.heavy,design:.rounded)).lineLimit(1).minimumScaleFactor(0.76).foregroundStyle(ink).padding(.horizontal,6).padding(.vertical,4).background(tint,in:RoundedRectangle(cornerRadius:8)).overlay(alignment:.bottom){Image(systemName:"triangle.fill").rotationEffect(.degrees(180)).font(.system(size:7)).foregroundStyle(tint).offset(y:5)}}}
private enum Expression{case worried,happy}
private struct StickFigure:View{let tint:Color;let phase:Double;let expression:Expression
    var body:some View{Canvas{ctx,s in let w=s.width,h=s.height,cx=w/2,headY=h*0.18,headR=w*0.20,neck=CGPoint(x:cx,y:h*0.36),hip=CGPoint(x:cx,y:h*0.64);let stride=CGFloat(sin(phase))*w*0.25;let arm=CGFloat(cos(phase))*w*0.29
        ctx.fill(Path(ellipseIn:CGRect(x:w*0.18,y:h*0.90,width:w*0.64,height:h*0.08)),with:.color(.black.opacity(0.4)))
        ctx.fill(Path(ellipseIn:CGRect(x:cx-headR,y:headY-headR,width:headR*2,height:headR*2)),with:.color(tint));let eyes=[cx-w*0.07,cx+w*0.07];for x in eyes{ctx.fill(Path(ellipseIn:CGRect(x:x,y:headY-1,width:2.2,height:2.2)),with:.color(ink))};var mouth=Path();mouth.move(to:CGPoint(x:cx-3,y:headY+4));mouth.addQuadCurve(to:CGPoint(x:cx+3,y:headY+4),control:CGPoint(x:cx,y:headY+(expression == .happy ? 8:1)));ctx.stroke(mouth,with:.color(ink),lineWidth:1.5)
        var body=Path();body.move(to:neck);body.addLine(to:hip);body.move(to:CGPoint(x:cx,y:h*0.42));body.addLine(to:CGPoint(x:cx-arm,y:h*0.48));body.addLine(to:CGPoint(x:cx-arm*1.25,y:h*0.60));body.move(to:CGPoint(x:cx,y:h*0.42));body.addLine(to:CGPoint(x:cx+arm,y:h*0.49));body.addLine(to:CGPoint(x:cx+arm*1.2,y:h*0.58));body.move(to:hip);body.addLine(to:CGPoint(x:cx+stride,y:h*0.80));body.addLine(to:CGPoint(x:cx+stride*1.5,y:h*0.94));body.move(to:hip);body.addLine(to:CGPoint(x:cx-stride,y:h*0.80));body.addLine(to:CGPoint(x:cx-stride*1.5,y:h*0.94));ctx.stroke(body,with:.color(tint),style:StrokeStyle(lineWidth:max(2,w*0.10),lineCap:.round,lineJoin:.round))
    }.accessibilityHidden(true)}
}
private struct TrainFront:View{let tint:Color;let open:Bool;var body:some View{Canvas{ctx,s in let w=s.width,h=s.height;let car=Path(roundedRect:CGRect(x:w*0.08,y:h*0.04,width:w*0.84,height:h*0.85),cornerRadius:8);ctx.fill(car,with:.color(Color(red:0.72,green:0.78,blue:0.80)));ctx.fill(Path(roundedRect:CGRect(x:w*0.14,y:h*0.11,width:w*0.72,height:h*0.31),cornerRadius:4),with:.color(ink));ctx.fill(Path(CGRect(x:w*0.08,y:h*0.44,width:w*0.84,height:h*0.10)),with:.color(tint));ctx.fill(Path(roundedRect:CGRect(x:w*0.38,y:h*0.57,width:w*0.24,height:h*0.31),cornerRadius:2),with:.color(open ? ink:tint));if open{ctx.fill(Path(CGRect(x:w*0.38,y:h*0.86,width:w*0.24,height:2)),with:.color(mint))};for x in [w*0.16,w*0.74]{ctx.fill(Path(ellipseIn:CGRect(x:x,y:h*0.62,width:w*0.085,height:w*0.085)),with:.color(warm))};ctx.stroke(Path(CGRect(x:w*0.20,y:h*0.91,width:w*0.60,height:1)),with:.color(.white.opacity(0.4)))}.accessibilityHidden(true)}}
