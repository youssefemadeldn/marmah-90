namespace Marmah90.Services.Helper;

public static class PhoneNormalizer
{
    // Egyptian mobiles (01xxxxxxxxx) become +20 1xxxxxxxxx; other numbers keep digits and a leading plus.
    public static string Normalize(string input)
    {
        var cleaned = new string(input.Where(c => char.IsAsciiDigit(c) || c == '+').ToArray());
        if (cleaned.StartsWith("0020")) cleaned = "+" + cleaned[2..];
        if (cleaned.StartsWith('+')) return cleaned;
        if (cleaned.Length == 11 && cleaned.StartsWith("01")) return "+20" + cleaned[1..];
        return cleaned;
    }

    public static bool IsValid(string input)
    {
        var normalized = Normalize(input);
        var digits = normalized.TrimStart('+');
        return digits.Length is >= 8 and <= 15 && digits.All(char.IsAsciiDigit);
    }
}
