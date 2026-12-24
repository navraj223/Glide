import Cocoa
var n = 0
func expect(_ test: Bool, line: Int = #line) {
    precondition(test, "Check failed at line \(line)")
    n += 1
}
var g = Gesture()
var time = 1.0
func send(_ event: Scroll) -> Response {
    time += 0.01
    return g.handle(event,time:time)
}
expect(Key.from([.option,.capsLock]) == .option)
expect(Key.from([.option,.command]) == nil)
expect(Key.from([.control,.shift]) == nil)
expect(Key.from([]) == nil)
for k in Key.allCases {expect(Key.from(k.flag) == k)}
expect(send(Scroll(key:nil,y:46)) == .pass)
expect(send(Scroll(key:.command,y:2)) == .pass)
expect(send(Scroll(key:.option,y:46,precise:false)) == .pass)
expect(send(Scroll(key:.option,x:14,y:2,phase:.began)) == .pass)
expect(send(Scroll(key:.option,x:1,y:4)) == .pass)
expect(send(Scroll(key:.option,y:-13,phase:.began)) == .adjust(.volume,0.02))
expect(send(Scroll(key:nil,y:-10)) == .consume)
expect(send(Scroll(key:nil,y:0,phase:.ended)) == .consume)
expect(send(Scroll(key:nil,y:-250,phase:[],momentum:.began)) == .consume)
expect(send(Scroll(key:.option,y:-50,phase:[],momentum:.ended)) == .consume)
expect(send(Scroll(key:nil,y:-20,phase:.began)) == .pass)
expect(send(Scroll(key:.option,y:-10,phase:[],momentum:.began)) == .pass)
expect(send(Scroll(key:.control,y:13,phase:.began)) == .adjust(.brightness,-0.02))
expect(send(Scroll(key:.control,y:13,natural:false)) == .adjust(.brightness,0.02))
g.reverse = true
g.speed = 0.5
expect(send(Scroll(key:.control,y:13)) == .adjust(.brightness,0.01))
expect(send(Scroll(key:.control,y:9999)) == .adjust(.brightness,0.045))
time += 1
expect(send(Scroll(key:nil,y:23)) == .pass)
expect(Control.volume.level(0.99,adding:0.08) == 1)
expect(Control.volume.level(0.01,adding:-0.3) == 0)
expect(Control.brightness.level(0.045,adding:-0.04) == 0.03)
var fake = LevelController()
var device:UInt32 = 2
var recorded:Double = 0
fake.lookup = { _ in Endpoint(id:device, value:0.5) { recorded = $0; return true } }
expect(fake.adjust(.volume,by:0.125,at:1) == 0.625)
expect(fake.adjust(.volume,by:0.125,at:1.1) == 0.75)
expect(recorded == 0.75)
device = 3
expect(fake.adjust(.volume,by:0.125,at:1.2) == 0.625)
expect(fake.adjust(.brightness,by:-0.125,at:1.22) == 0.375)
expect(fake.adjust(.brightness,by:0.125,at:2.22) == 0.625)
fake.lookup = { _ in nil }
expect(fake.adjust(.volume,by:0.1,at:3) == nil)
fake.lookup = { _ in Endpoint(id:2,value:0.5) { _ in false } }
expect(fake.adjust(.brightness,by:0.1,at:4) == nil)
let combo = Key.modifiers([.control,.option])!
let letter = Key([], "V", code:9)
let chord = Key(.option,"⌥V",code:9)
for key in Key.allCases + [combo,letter,chord] { expect(Key(rawValue:key.rawValue) == key) }
expect(Key(rawValue:"⌥  Option") == .option)
expect(Key.resolve(.option,[.option,.control]){_ in false} == .option)
expect(Key.resolve([.control,.option],[combo,.control]){_ in false} == combo)
expect(Key.resolve([],[letter,.control]){$0 == 9} == letter)
expect(Key.resolve([],[letter,.control]){_ in false} == nil)
expect(Key.resolve(.option,[chord,.option]){$0 == 9} == chord)
expect(Key.resolve(.option,[chord,.option]){_ in false} == .option)
expect(Key.resolve(.shift,[letter,.control]){_ in true} == nil)
print("Passed \(n) checks")
