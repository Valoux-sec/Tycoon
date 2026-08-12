using System;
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

        [Header("Spatial Scene References")]
        [SerializeField] private bool sceneAuthoritative = true;
        [SerializeField] private Collider interactionZone;
        [SerializeField] private Transform constructionSlots;
        [SerializeField] private Transform entrance;
        [SerializeField] private Transform exit;
        [SerializeField] private Transform cameraFocus;

        public string RoomId => roomId;
        public string Theme => theme;
        public Vector3 RoomSize => roomSize;
        public int UnlockShopLevel => unlockShopLevel;
        public bool IsUnlocked => unlocked;
        public bool IsSceneAuthoritative => sceneAuthoritative;
        public Collider InteractionZone => interactionZone;
        public Transform ConstructionSlots => constructionSlots;
        public Transform Entrance => entrance;
        public Transform Exit => exit;
        public Transform CameraFocus => cameraFocus;

        public void Configure(string id, string roomTheme, Vector3 size, int unlockLevel, bool isUnlocked)
        {
            roomId = id;
            theme = roomTheme;
            roomSize = size;
            unlockShopLevel = unlockLevel;
            unlocked = isUnlocked;
            ResolveSceneReferences();
        }

        public void MarkRuntimeGenerated()
        {
            sceneAuthoritative = false;
        }

        public void MarkSceneAuthoritative()
        {
            sceneAuthoritative = true;
        }

        public void ResolveSceneReferences()
        {
            interactionZone = interactionZone != null
                ? interactionZone
                : FindChildComponent<Collider>("InteractionZone");
            constructionSlots = constructionSlots != null
                ? constructionSlots
                : FindChildTransform("ConstructionSlots");
            entrance = entrance != null ? entrance : FindChildTransform("Entrance", "RoomEntryPoint");
            exit = exit != null ? exit : FindChildTransform("Exit", "RoomExitPoint");
            cameraFocus = cameraFocus != null ? cameraFocus : FindChildTransform("CameraFocus");
        }

        public bool TryGetConstructionSlot(string itemId, out Transform slot)
        {
            return TryFindSlot(itemId, false, out slot);
        }

        public bool TryGetWorkbenchSlot(string benchId, out Transform slot)
        {
            return TryFindSlot(benchId, true, out slot);
        }

        public bool TryGetWorkbenchWorkPoint(string benchId, out Transform workPoint)
        {
            workPoint = null;
            if (constructionSlots == null || string.IsNullOrEmpty(benchId)) return false;

            string[] names =
            {
                $"BenchWorkPoint_{benchId}",
                $"WorkbenchWorkPoint_{benchId}",
                $"WorkPoint_{benchId}"
            };
            foreach (var name in names)
            {
                workPoint = FindDescendant(constructionSlots, name);
                if (workPoint != null) return true;
            }
            return false;
        }

        private bool TryFindSlot(string id, bool workbench, out Transform slot)
        {
            slot = null;
            if (constructionSlots == null || string.IsNullOrEmpty(id)) return false;

            string[] names = workbench
                ? new[] { $"WorkbenchSlot_{id}", $"Slot_{id}", $"Workbench_{id}", id }
                : new[] { $"Slot_{id}", id };
            foreach (var name in names)
            {
                slot = FindDescendant(constructionSlots, name);
                if (slot != null) return true;
            }

            if (!workbench) return false;
            foreach (var candidate in constructionSlots.GetComponentsInChildren<Transform>(true))
            {
                if (candidate == constructionSlots) continue;
                if (candidate.name.ToLowerInvariant().Contains(id.ToLowerInvariant())
                    && candidate.name.ToLowerInvariant().Contains("slot"))
                {
                    slot = candidate;
                    return true;
                }
            }
            return false;
        }

        private Transform FindChildTransform(params string[] names)
        {
            foreach (var name in names)
            {
                var result = FindDescendant(transform, name);
                if (result != null) return result;
            }
            return null;
        }

        private T FindChildComponent<T>(params string[] names) where T : Component
        {
            foreach (var name in names)
            {
                var result = FindDescendant(transform, name);
                if (result == null) continue;
                var component = result.GetComponent<T>();
                if (component != null) return component;
            }
            return null;
        }

        private static Transform FindDescendant(Transform root, string targetName)
        {
            if (root == null || string.IsNullOrEmpty(targetName)) return null;
            foreach (var candidate in root.GetComponentsInChildren<Transform>(true))
            {
                if (candidate != root && string.Equals(candidate.name, targetName, StringComparison.OrdinalIgnoreCase))
                    return candidate;
            }
            return null;
        }
    }
}
