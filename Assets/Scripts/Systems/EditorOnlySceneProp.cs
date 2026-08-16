using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public class EditorOnlySceneProp : MonoBehaviour
    {
        private void Awake()
        {
            gameObject.SetActive(false);
        }
    }
}
