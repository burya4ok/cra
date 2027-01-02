import Foundation

/// The share sheet's "Saved" screen: how wide the capsule naming the link's place and the Done button are, in points.
public enum SharePickerLayout {
    /// The capsule in TidBITS' picture of Arc Search's sheet, which names a short place.
    public static let usualWidth = 239.0

    public static func doneWidth(sheet: Double) -> Double { min(334, sheet - 40) }

    /// Wide enough for its text, glyph and chevrons (`content`), and never wider than Done: at the picture's width
    /// "Choose a Destination" lost its last letters, as a long Space name or translation did. A longer text still
    /// ends in "…".
    public static func pickerWidth(content: Double, sheet: Double) -> Double {
        min(max(usualWidth, content.rounded(.up)), doneWidth(sheet: sheet))
    }
}
