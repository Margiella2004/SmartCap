import SwiftUI

/// Line icons from the Hairline set (MIT, see `Assets.xcassets/Icons`), drawn
/// at 20 px with a 1.5 line. They take the foreground colour.
enum HL: String {
    case today = "grid-2x2"
    case journal = "notebook-text"
    case help
    case user
    case bottle = "pill-bottle"
    case pill
    case check
    case smile
    case volume
    case arrowUpRight = "arrow-up-right"
    case arrowRight = "arrow-right"
    case arrowLeft = "arrow-left"
    case close = "x"
    case plus
    case more
    case battery
    case batteryFull = "battery-full"
    case batteryMedium = "battery-medium"
    case batteryLow = "battery-low"
    case mapPin = "map-pin"
    case bell
    case settings
    case list
    case phone
    case message = "message-circle"
    case pencil
    case chevronLeft = "chevron-left"
    case chevronRight = "chevron-right"
    case lightbulb
    case mute = "volume-x"
    case moon
    case locate
    case compass
    case navigation
    case layers
    case crosshair
    case undo
    case info
    case scan
    case chip = "cpu"
    case box

    var image: Image { Image("hl." + rawValue).renderingMode(.template) }

    /// The icon in a square of `size` points. Decorative unless labelled by its parent.
    func view(size: CGFloat = 20) -> some View {
        image.resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
    }
}
