using System;
using System.Globalization;
using System.Windows;
using System.Windows.Data;

namespace MusicBar.Views;

/// <summary>
/// Visible when a setting has the value named by the parameter (an enum's name, or several separated by commas),
/// collapsed otherwise: the settings window shows a style's own options only while that style is chosen. A "!" in
/// front turns it round ("!Off": visible for any value but Off).
/// </summary>
public sealed class EnumVisibilityConverter : IValueConverter
{
    public object Convert(object? value, Type targetType, object? parameter, CultureInfo culture)
    {
        string now = value?.ToString() ?? "", names = parameter?.ToString() ?? "";
        bool not = names.StartsWith('!');
        bool match = false;
        foreach (var name in names.TrimStart('!').Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries))
            match |= string.Equals(name, now, StringComparison.OrdinalIgnoreCase);
        return match != not ? Visibility.Visible : Visibility.Collapsed;
    }

    public object ConvertBack(object? value, Type targetType, object? parameter, CultureInfo culture) => Binding.DoNothing;
}
