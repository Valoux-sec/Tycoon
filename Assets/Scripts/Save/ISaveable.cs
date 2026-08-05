namespace ElectronicsRepairTycoon.Save
{
    /// <summary>
    /// Canonical dispatch order for ISaveable.SaveState/LoadState.
    /// Lower runs first. The order encodes the real dependencies between systems:
    /// upgrades and progression carry the content flags every other system queries,
    /// benches must exist and be restored before employees are assigned to them,
    /// and customers come last because restoring the queue spawns visuals that
    /// query benches and technicians.
    /// </summary>
    public static class SaveOrder
    {
        public const int Upgrades = 0;
        public const int Progression = 10;
        public const int Stock = 15;
        public const int Buildings = 20;
        public const int Operations = 25;
        public const int Employees = 30;
        public const int Customers = 40;
    }

    /// <summary>
    /// Interface for any system or object that needs to save and load its state.
    /// </summary>
    public interface ISaveable
    {
        /// <summary>
        /// Deterministic dispatch order (lowest first). Use the <see cref="SaveOrder"/> constants.
        /// </summary>
        int SaveLoadOrder { get; }

        /// <summary>
        /// Collects data from the object to populate the save game state.
        /// </summary>
        void SaveState(SaveData saveData);

        /// <summary>
        /// Restores the object's state from the save game state.
        /// </summary>
        void LoadState(SaveData saveData);
    }
}
