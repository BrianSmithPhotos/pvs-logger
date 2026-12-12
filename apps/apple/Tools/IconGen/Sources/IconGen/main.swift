import Foundation
import IconForge

// Run from apps/apple:
//
//   swift run --package-path Tools/IconGen IconGen app Solar/Assets.xcassets/AppIcon.appiconset
//   swift run --package-path Tools/IconGen IconGen sheet <dir>
//
// "sheet" writes a proof with 64, 32 and 16 under each candidate, on each
// palette: an icon judged at 1024 alone is how you end up with one that is mud at 16.

let args = CommandLine.arguments
guard args.count > 2, ["app", "sheet"].contains(args[1]) else {
    print("usage: IconGen app <AppIcon.appiconset> | sheet <dir>")
    exit(1)
}
let out = URL(fileURLWithPath: args[2])

switch args[1] {
case "app":
    try AssetCatalog.writeAppIconSet(at: out, palette: .teal, artwork: sunOverPanel)
    print("wrote the app icon to \(out.path)")
default:
    let entries = [ContactSheet.Entry(name: "sun over panel", artwork: sunOverPanel),
                   ContactSheet.Entry(name: "sun path", artwork: sunPath),
                   ContactSheet.Entry(name: "day curve", artwork: dayCurve),
                   ContactSheet.Entry(name: "sun rays", artwork: sunRays)]
    for (name, palette) in [("teal", Palette.teal), ("green", .green), ("blue", .blue)] {
        try Icon.writePNG(ContactSheet.render(entries, palette: palette, columns: 4),
                          to: out.appendingPathComponent("icon-proof-\(name).png"))
    }
    print("wrote icon proofs to \(out.path)")
}
