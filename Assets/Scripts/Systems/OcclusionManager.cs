using UnityEngine;
using System.Collections.Generic;

namespace ElectronicsRepairTycoon.Systems
{
    public class OcclusionManager : MonoBehaviour
    {
        public static OcclusionManager Instance { get; private set; }
        private static Material s_shaderGuard;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
        private static void EnsureTransparentVariant()
        {
            var shader = Shader.Find("Universal Render Pipeline/Lit");
            if (shader == null) return;
            s_shaderGuard = new Material(shader);
            s_shaderGuard.SetFloat("_Surface", 1f);
            s_shaderGuard.SetFloat("_Blend", 0f);
            s_shaderGuard.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            s_shaderGuard.EnableKeyword("_BLENDMODE_ALPHA");
            s_shaderGuard.EnableKeyword("_ALPHABLEND_ON");
            s_shaderGuard.name = "OcclusionGuard_Transparent";
        }

        [SerializeField] private float updateInterval = 0.1f;
        [SerializeField] private float targetHeightOffset = 0.7f;
        [SerializeField, Range(0f, 1f)] private float minAlpha = 0.15f;

        private Camera targetCamera;
        private readonly List<Transform> targets = new List<Transform>();
        private readonly List<OccludableObject> allOccludables = new List<OccludableObject>();
        private HashSet<OccludableObject> activeOccluders = new HashSet<OccludableObject>();
        private HashSet<OccludableObject> nextOccluders = new HashSet<OccludableObject>();
        private float timer;
        private float refreshOccludablesTimer;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
        }

        private void Start()
        {
            targetCamera = ResolveTargetCamera();
            Debug.Log(targetCamera != null
                ? $"[Dbg][Occ] Camera active: {targetCamera.name} ({targetCamera.transform.position})"
                : "[Dbg][Occ] No active camera found");

            var existingTargets = FindObjectsByType<OcclusionTarget>();
            foreach (var t in existingTargets)
                RegisterTarget(t.transform);

            RefreshOccludables();
        }

        public void RegisterTarget(Transform target)
        {
            if (target == null) return;
            if (!targets.Contains(target))
                targets.Add(target);
        }

        public void UnregisterTarget(Transform target)
        {
            targets.Remove(target);
        }

        private void RefreshOccludables()
        {
            allOccludables.Clear();
            allOccludables.AddRange(FindObjectsByType<OccludableObject>());
        }

        private void Update()
        {
            if (targetCamera == null || !targetCamera.isActiveAndEnabled)
                targetCamera = ResolveTargetCamera();
            if (targetCamera == null) return;

            timer += Time.deltaTime;
            if (timer < updateInterval) return;
            timer = 0f;

            targets.RemoveAll(t => t == null);

            refreshOccludablesTimer += updateInterval;
            if (refreshOccludablesTimer >= 1f)
            {
                refreshOccludablesTimer = 0f;
                RefreshOccludables();
            }

            CheckOcclusionScreenSpace();
        }

        private void CheckOcclusionScreenSpace()
        {
            if (targets.Count == 0 || allOccludables.Count == 0)
            {
                ClearActiveOccluders();
                return;
            }

            nextOccluders.Clear();

            foreach (var target in targets)
            {
                if (target == null) continue;

                Vector3 targetWorldPos = target.position + Vector3.up * targetHeightOffset;

                foreach (var occludable in allOccludables)
                {
                    if (occludable == null) continue;
                    if (nextOccluders.Contains(occludable)) continue;

                    if (occludable.CheckOccludesTarget(targetWorldPos, targetCamera))
                        nextOccluders.Add(occludable);
                }
            }

            foreach (var occ in activeOccluders)
            {
                if (occ != null && !nextOccluders.Contains(occ))
                {
                    occ.SetTargetAlpha(1f);
                    Debug.Log($"[Dbg][Occ] {occ.name} -> opaque");
                }
            }

            foreach (var occ in nextOccluders)
            {
                if (occ != null && !activeOccluders.Contains(occ))
                {
                    occ.SetTargetAlpha(minAlpha);
                    Debug.Log($"[Dbg][Occ] {occ.name} -> transparent ({minAlpha:F2})");
                }
            }

            var previousOccluders = activeOccluders;
            activeOccluders = nextOccluders;
            nextOccluders = previousOccluders;
            nextOccluders.Clear();
        }

        private Camera ResolveTargetCamera()
        {
            var main = SceneCamera.Main;
            if (main != null && main.isActiveAndEnabled) return main;

            var cameras = Camera.allCameras;
            for (int i = 0; i < cameras.Length; i++)
            {
                if (cameras[i] != null && cameras[i].isActiveAndEnabled)
                    return cameras[i];
            }

            return null;
        }

        private void ClearActiveOccluders()
        {
            foreach (var occ in activeOccluders)
            {
                if (occ != null)
                {
                    occ.SetTargetAlpha(1f);
                    Debug.Log($"[Dbg][Occ] {occ.name} -> opaque (targets cleared)");
                }
            }

            activeOccluders.Clear();
            nextOccluders.Clear();
        }
    }
}
