namespace ElectronicsRepairTycoon.Utils
{
    public static class CurrencyFormatter
    {
        /// <summary>
        /// Formats double currency value into euro notation.
        /// </summary>
        public static string FormatEuro(double value)
        {
            return $"{value:F2} €";
        }
    }
}
