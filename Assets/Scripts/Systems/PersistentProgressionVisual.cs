using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public class PersistentProgressionVisual : MonoBehaviour
    {
        [SerializeField] private string visualId;

        public string VisualId => visualId;

        public void SetVisualId(string id)
        {
            visualId = id;
        }
    }
}
