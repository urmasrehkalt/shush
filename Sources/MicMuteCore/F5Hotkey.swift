public enum F5Hotkey {
    public static func shouldToggle(keyCode: Int64, isRepeat: Bool, hasOtherModifiers: Bool) -> Bool {
        keyCode == 96 && !isRepeat && !hasOtherModifiers
    }
}
