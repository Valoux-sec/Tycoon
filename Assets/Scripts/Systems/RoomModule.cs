using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public sealed class RoomModule : MonoBehaviour
    {
        [SerializeField] private string roomId;
        [SerializeField] private string theme;
        [SerializeField] private Vector3 roomSize;
        [SerializeField] private int unlockShopLevel;
        [SerializeField] private bool unlocked;

        public string RoomId => roomId;
        public string Theme => theme;
        public Vector3 RoomSize => roomSize;
        public int UnlockShopLevel => unlockShopLevel;
        public bool IsUnlocked => unlocked;

        public void Configure(string id, string roomTheme, Vector3 size, int unlockLevel, bool isUnlocked)
        {
            roomId = id;
            theme = roomTheme;
            roomSize = size;
            unlockShopLevel = unlockLevel;
            unlocked = isUnlocked;
        }
    }
}
