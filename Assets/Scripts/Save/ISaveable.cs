namespace ElectronicsRepairTycoon.Save
{
    /// <summary>
    /// Interface for any system or object that needs to save and load its state.
    /// </summary>
    public interface ISaveable
    {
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
