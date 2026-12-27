import AppKit

// Usage: cutout <input image> <output png>
let args = CommandLine.arguments
guard let image = NSImage(contentsOfFile: args[1])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fatalError("No image") }
precondition(!Cutout.isClear(image))
do {
    guard let cut = try Cutout.subject(of: image) else { print("CUTOUT no subject"); exit(0) }
    precondition(Cutout.isClear(cut))
    try NSBitmapImageRep(cgImage: cut).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
    print("CUTOUT OK", image.width, image.height, "->", cut.width, cut.height)
} catch { print("CUTOUT unavailable here:", error.localizedDescription) }
