namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Interface for any system or object that updates at regular intervals controlled by the TimeManager.
    /// </summary>
    public interface ITickable
    {
        /// <summary>
        /// Updates the object state by the given time delta.
        /// </summary>
        void Tick(float deltaTime);
    }
}
