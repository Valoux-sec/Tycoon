using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public class PersistentWorkbenchVisual : MonoBehaviour
    {
        [SerializeField] private string benchId;

        public string BenchId => benchId;

        public void SetBenchId(string id)
        {
            benchId = id;
        }
    }
}
