import Foundation

/// This is a simplified direct-ride puzzle, not a route planner or actual timetable.
/// Only nearby directions and the listed target stops count; a long detour around the circular Yamanote line is excluded.
public enum Destination: String, CaseIterable, Codable, Sendable {
    case takadanobaba = "高田馬場", ikebukuro = "池袋", akabane = "赤羽", musashiurawa = "武蔵浦和", omiya = "大宮"
    case shibuya = "渋谷", shinagawa = "品川", musashikosugi = "武蔵小杉", yokohama = "横浜", ochanomizu = "御茶ノ水", akihabara = "秋葉原"
    public var region: String {
        switch self {
        case .omiya,.musashiurawa: "埼玉方面？"
        case .takadanobaba,.ikebukuro,.akabane: "都内北方面？"
        case .shibuya,.shinagawa: "都内南方面？"
        case .musashikosugi,.yokohama: "神奈川方面？"
        case .ochanomizu,.akihabara: "都内東方面？"
        }
    }
}
public enum Service: String, CaseIterable, Sendable {
    case yamanoteOuter, yamanoteInner, saikyoLocal, shonanNorth, shonanSouth, sobuEast
    public var line: String {
        switch self { case .yamanoteOuter,.yamanoteInner: "山手線"; case .saikyoLocal: "埼京線"; case .shonanNorth,.shonanSouth: "湘南新宿ライン"; case .sobuEast: "中央・総武線" }
    }
    public var direction: String {
        switch self { case .yamanoteOuter: "外回り・池袋方面";case .yamanoteInner: "内回り・渋谷方面";case .saikyoLocal:"各停・大宮行";case .shonanNorth:"普通・小金井行";case .shonanSouth:"普通・大船行";case .sobuEast:"各停・千葉行" }
    }
    public var stops: [Destination] {
        switch self {case .yamanoteOuter:[.takadanobaba,.ikebukuro];case .yamanoteInner:[.shibuya,.shinagawa];case .saikyoLocal:[.ikebukuro,.akabane,.musashiurawa,.omiya];case .shonanNorth:[.ikebukuro,.akabane,.omiya];case .shonanSouth:[.shibuya,.musashikosugi,.yokohama];case .sobuEast:[.ochanomizu,.akihabara]}
    }
}
public struct Train: Equatable, Sendable, Identifiable {
    public let id: Int
    public var service: Service
    public var capacity: Int
    public var boarded: Int = 0
    public var departsAt: Double
    public var isBoarding: Bool = true
    var generation = 0
    public var seatsLeft: Int { max(0,capacity-boarded) }
    public func accepts(_ destination: Destination) -> Bool { isBoarding && seatsLeft>0 && service.stops.contains(destination) }
}
/// Normalized concourse coordinates: y=1 at the gate, y=0 at the boarding line.
public struct WorldPoint: Equatable, Sendable {
    public let x: Double, y: Double
    public init(x: Double,y: Double){self.x=min(1,max(0,x.isFinite ? x:0.5));self.y=min(1,max(0,y.isFinite ? y:0.5))}
    public func distance(to other:WorldPoint)->Double{hypot(other.x-x,other.y-y)}
    public func toward(_ other:WorldPoint,fraction:Double)->WorldPoint{let q=min(1,max(0,fraction));return WorldPoint(x:x+(other.x-x)*q,y:y+(other.y-y)*q)}
}
public struct Passenger: Equatable, Sendable, Identifiable {
    public let id: Int
    public let destination: Destination
    public let spawnedAt: Double
    public fileprivate(set) var revealsAt: Double
    public fileprivate(set) var deadline: Double
    public let defaultPlatform: Int
    public fileprivate(set) var position: WorldPoint
    fileprivate var segmentOrigin:WorldPoint
    fileprivate var segmentStart:Double
    fileprivate var revealRemaining:Double=0
    public let speed:Double
    public fileprivate(set) var isHeld=false
    public var target:WorldPoint{WorldPoint(x:(Double(defaultPlatform)+0.5)/4,y:0)}
    public func progress(at elapsed: Double) -> Double { 1-position.y }
    public func isRevealed(at elapsed: Double) -> Bool { elapsed>=revealsAt || showsRouteHint(at:elapsed) }
    public func showsRouteHint(at elapsed:Double)->Bool{position.y<=0.44 || (!isHeld && deadline-elapsed<=3.2)}
    public func hint(at elapsed: Double) -> String { isRevealed(at:elapsed) ? destination.rawValue+"へ！" : destination.region }
    fileprivate mutating func move(to elapsed:Double){guard !isHeld else{return};let duration=deadline-segmentStart;position=segmentOrigin.toward(target,fraction:duration<=0 ? 1:(elapsed-segmentStart)/duration)}
}
public enum DispatchResult: Equatable, Sendable {
    case guided(points:Int, early:Bool), automatic, wrong, missed, blocked, ignored
}
public struct DispatchEvent: Equatable, Sendable, Identifiable {
    public let id: Int
    public let passenger: Passenger
    public let platform: Int
    public let time: Double
    public let result: DispatchResult
}
public struct GameEngine: Sendable {
    public static let duration = 30.0
    public private(set) var elapsed = 0.0
    public var remaining: Double { max(0,Self.duration-elapsed) }
    public var isFinished: Bool { remaining<=0 }
    public private(set) var score=0, combo=0, longestCombo=0, guided=0, automatic=0, wrong=0, missed=0
    public private(set) var trains: [Train]
    public private(set) var passengers: [Passenger] = []
    public private(set) var events: [DispatchEvent] = []
    private var nextSpawn = 2.8
    private var nextID = 0, eventID = 0
    private var rng: UInt64
    public static let maxCrowd=4
    public init(seed:UInt64=1) {
        rng=seed==0 ? 0x9E3779B97F4A7C15:seed
        trains=[Train(id:0,service:.yamanoteOuter,capacity:3,departsAt:13),Train(id:1,service:.saikyoLocal,capacity:4,departsAt:15),Train(id:2,service:.shonanSouth,capacity:3,departsAt:11),Train(id:3,service:.sobuEast,capacity:3,departsAt:14)]
        // One clear tutorial rider, then a gradual ramp.
        spawn(.ikebukuro,defaultPlatform:3,originX:0.32)
    }
    public func validPlatforms(for destination:Destination)->[Int]{ trains.filter{$0.accepts(destination)}.map(\.id) }
    public func passenger(_ id:Int)->Passenger?{passengers.first{$0.id==id}}
    public mutating func advance(by delta:Double){
        guard delta.isFinite,delta>0,!isFinished else{return}
        let end=min(Self.duration,elapsed+delta)
        while elapsed<end {
            let deadline=passengers.filter{!$0.isHeld}.map(\.deadline).min() ?? .infinity
            let trainEvent=trains.map{$0.isBoarding ? $0.departsAt:$0.departsAt+1.4}.min() ?? .infinity
            let next=min(end,deadline,trainEvent,nextSpawn)
            elapsed=next
            for i in passengers.indices {passengers[i].move(to:elapsed)}
            if isFinished {for p in passengers {missed+=1;score=max(0,score-20);appendEvent(p,p.defaultPlatform,.missed)};passengers=[];combo=0;break}
            // A departure is processed before a simultaneous arrival/boarding attempt.
            for i in trains.indices {
                if trains[i].isBoarding && trains[i].departsAt<=elapsed {trains[i].isBoarding=false}
                else if !trains[i].isBoarding && trains[i].departsAt+1.4<=elapsed {replaceTrain(i)}
            }
            let due=passengers.filter{!$0.isHeld && $0.deadline<=elapsed}.map(\.id)
            for id in due {if let p=passenger(id){_ = board(id:id,platform:p.defaultPlatform,manual:false)}}
            if nextSpawn<=elapsed {
                if remaining>=5.0 && passengers.count < Self.maxCrowd {spawnRandom()}
                nextSpawn=elapsed+(elapsed<10 ? 3.1 : elapsed<20 ? 2.7:2.2)
            }
        }
    }
    /// Freeze only this rider, including the local reveal timer. Global time and other trains continue.
    @discardableResult public mutating func hold(id:Int)->Bool{
        guard !isFinished,let i=passengers.firstIndex(where:{$0.id==id}),!passengers[i].isHeld else{return false}
        passengers[i].move(to:elapsed)
        passengers[i].revealRemaining=passengers[i].isRevealed(at:elapsed) ? 0:max(0,passengers[i].revealsAt-elapsed)
        passengers[i].isHeld=true
        if passengers[i].revealRemaining>0 {passengers[i].revealsAt = .infinity}
        return true
    }
    @discardableResult public mutating func drag(id:Int,to point:WorldPoint)->Bool{
        guard !isFinished,let i=passengers.firstIndex(where:{$0.id==id}),passengers[i].isHeld else{return false}
        passengers[i].position=point
        if passengers[i].showsRouteHint(at:elapsed){passengers[i].revealRemaining=0;passengers[i].revealsAt=elapsed}
        return true
    }
    /// Release from precisely the clamped point, never the original spawn position.
    @discardableResult public mutating func release(id:Int,at point:WorldPoint)->Bool{
        guard !isFinished,let i=passengers.firstIndex(where:{$0.id==id}),passengers[i].isHeld else{return false}
        let distance=point.distance(to:passengers[i].target)
        passengers[i].position=point;passengers[i].segmentOrigin=point;passengers[i].segmentStart=elapsed
        passengers[i].deadline=elapsed+max(1.8,distance/passengers[i].speed)
        passengers[i].revealsAt=elapsed+passengers[i].revealRemaining
        passengers[i].isHeld=false
        return true
    }
    /// nil = not time for a hint; [] = no presently boardable correct train.
    public func hintPlatforms(for id:Int)->[Int]?{
        guard let p=passenger(id),p.showsRouteHint(at:elapsed) else{return nil}
        return validPlatforms(for:p.destination)
    }
    @discardableResult public mutating func guide(id:Int,to platform:Int)->DispatchResult{board(id:id,platform:platform,manual:true)}
    private mutating func board(id:Int,platform:Int,manual:Bool)->DispatchResult {
        guard !isFinished,let idx=passengers.firstIndex(where:{$0.id==id}),trains.indices.contains(platform) else{return .ignored}
        let p=passengers[idx]
        guard trains[platform].isBoarding,trains[platform].seatsLeft>0 else {
            if manual{return .blocked} // Can try another train; do not discard the rider.
            missed+=1;combo=0;score=max(0,score-20);passengers.remove(at:idx);appendEvent(p,platform,.missed);return .missed
        }
        trains[platform].boarded+=1;passengers.remove(at:idx)
        let result:DispatchResult
        if !trains[platform].service.stops.contains(p.destination){wrong+=1;combo=0;score=max(0,score-50);result = .wrong}
        else if manual {guided+=1;combo+=1;longestCombo=max(longestCombo,combo);let early = !p.isRevealed(at:elapsed);let points=(early ? 120:100)+min(5,combo-1)*20;score+=points;result = .guided(points:points,early:early)}
        else {automatic+=1;combo=0;score+=25;result = .automatic}
        appendEvent(p,platform,result);return result
    }
    private mutating func appendEvent(_ p:Passenger,_ platform:Int,_ result:DispatchResult){events.append(DispatchEvent(id:eventID,passenger:p,platform:platform,time:elapsed,result:result));eventID+=1;if events.count>24{events.removeFirst(events.count-24)}}
    private mutating func random(_ n:Int)->Int{rng ^= rng<<13;rng ^= rng>>7;rng ^= rng<<17;return Int(rng%UInt64(n))}
    private mutating func spawnRandom(){
        let available=trains.filter{$0.isBoarding && $0.seatsLeft>0 && $0.departsAt-elapsed>2.3}
        let destinations=Destination.allCases.filter{d in available.contains{$0.service.stops.contains(d)}}
        guard !destinations.isEmpty else{return}
        let dest=destinations[random(destinations.count)], fallback=random(trains.count)
        let slots=[0.08,0.36,0.64,0.92];let offset=random(slots.count)
        let points=slots.indices.map{slots[($0+offset)%slots.count]}
        let positions=passengers.map(\.position)
        let d:(Double)->Double={v in positions.map{abs(v-$0.x)+0.6*abs(1-$0.y)}.min() ?? 2}
        let x=points.max{d($0)<d($1)} ?? 0.5
        spawn(dest,defaultPlatform:fallback,originX:x)
    }
    private mutating func spawn(_ dest:Destination,defaultPlatform:Int,originX:Double){
        let lifetime=elapsed<10 ? 10.0:elapsed<20 ? 9.0:8.0
        let point=WorldPoint(x:originX,y:1),target=WorldPoint(x:(Double(defaultPlatform)+0.5)/4,y:0)
        passengers.append(Passenger(id:nextID,destination:dest,spawnedAt:elapsed,revealsAt:elapsed+1.35,deadline:elapsed+lifetime,defaultPlatform:defaultPlatform,position:point,segmentOrigin:point,segmentStart:elapsed,speed:point.distance(to:target)/lifetime));nextID+=1
    }
    private mutating func replaceTrain(_ i:Int){
        let g=trains[i].generation+1
        let service:Service
        switch i{case 0:service=g.isMultiple(of:2) ? .yamanoteOuter:.yamanoteInner;case 1:service = .saikyoLocal;case 2:service=g.isMultiple(of:2) ? .shonanSouth:.shonanNorth;default:service = .sobuEast}
        trains[i]=Train(id:i,service:service,capacity:i==1 ? 4:3,departsAt:elapsed+(i==2 ? 10.0:12.0),generation:g)
    }
}
