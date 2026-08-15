using System.Collections.Generic;
using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public sealed class FinalSceneBakeState : MonoBehaviour
    {
        [SerializeField] private List<string> manifestPaths = new List<string>();
        [SerializeField] private List<string> tombstonePaths = new List<string>();

        public List<string> ManifestPaths => manifestPaths;
        public List<string> TombstonePaths => tombstonePaths;
    }
}
