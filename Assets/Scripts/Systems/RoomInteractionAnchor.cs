using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public sealed class RoomInteractionAnchor : MonoBehaviour
    {
        [SerializeField] private string roomId;

        public string RoomId => roomId;

        public void SetRoomId(string id)
        {
            roomId = id;
        }
    }
}
