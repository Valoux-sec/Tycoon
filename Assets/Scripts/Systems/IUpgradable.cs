namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Interface representing any object or station that can be upgraded.
    /// </summary>
    public interface IUpgradable
    {
        int Level { get; }
        double GetUpgradeCost();
        void Upgrade();
        bool CanUpgrade();
    }
}
