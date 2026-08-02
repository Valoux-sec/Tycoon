using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Systems;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// Transparent glowing preview of an improvement model built with the same procedural
    /// generator as the real object. Shows at the target spot while inspecting and plays a
    /// construction animation (rise from the floor, scale pop, fade out) after a purchase.
    /// </summary>
    public class GhostPreview : MonoBehaviour
    {
        private GameObject ghost;
        private readonly List<Material> ghostMaterials = new List<Material>();
        private bool showing;
        private Coroutine buildRoutine;
        private float currentAlpha = 0f;
        private Color ghostColor = new Color(0.25f, 0.9f, 1f);
        private InspectionTarget target;
        private Transform trackedVisual;

        private void Update()
        {
            if (ghost != null && showing && buildRoutine == null)
            {
                Vector3 p = ResolvePosition();
                ghost.transform.position = new Vector3(p.x, 0f, p.z);
            }
        }

        public void Show(InspectionTarget target)
        {
            if (buildRoutine != null)
            {
                StopCoroutine(buildRoutine);
                buildRoutine = null;
            }

            this.target = target;
            trackedVisual = ResolveTrackedVisual();

            if (ghost == null)
            {
                ghost = ModelGenerator.CreateDetailedBench(gameObject);
                ghost.name = "GhostPreview";
                ghostMaterials.Clear();
                foreach (var r in ghost.GetComponentsInChildren<Renderer>())
                {
                    var mat = CreateGhostMaterial(Color.white);
                    ghostMaterials.Add(mat);
                    r.material = mat;
                }
            }

            SetGhostBaseColor(target.tier != null ? target.tier.tierColor : new Color(0.25f, 0.9f, 1f));
            Vector3 p = ResolvePosition();
            ghost.transform.position = new Vector3(p.x, 0f, p.z);
            ghost.SetActive(true);
            showing = true;
            SetGhostAlpha(0f);
            StartCoroutine(FadeTo(0.55f, 0.25f));
        }

        public void Hide()
        {
            if (buildRoutine != null)
            {
                StopCoroutine(buildRoutine);
                buildRoutine = null;
            }
            showing = false;
            trackedVisual = null;
            if (ghost != null) ghost.SetActive(false);
        }

        private Vector3 ResolvePosition()
        {
            if (target == null)
                return ghost != null ? ghost.transform.position : transform.position;

            if (trackedVisual != null)
                return trackedVisual.position;

            if (IsometricSetup.Instance != null)
            {
                var position = IsometricSetup.Instance.ResolveWorkbenchVisualPosition(target.benchId);
                if (position != Vector3.zero)
                    return position;
            }

            return target.position;
        }

        private Transform ResolveTrackedVisual()
        {
            if (target == null || IsometricSetup.Instance == null) return null;
            var root = IsometricSetup.Instance.ResolveWorkbenchTransform(target.benchId);
            if (root == null) return null;
            var model = root.Find("BenchModel");
            return model != null ? model : root;
        }

        public void PlayBuildAnimation()
        {
            if (ghost == null || buildRoutine != null) return;
            buildRoutine = StartCoroutine(BuildRoutine());
        }

        private IEnumerator BuildRoutine()
        {
            Vector3 basePos = ghost.transform.position;
            Vector3 baseScale = ghost.transform.localScale;
            float t = 0f;
            while (t < 0.45f)
            {
                t += Time.deltaTime;
                float k = Mathf.Clamp01(t / 0.45f);
                ghost.transform.position = basePos + Vector3.up * (0.7f * k);
                ghost.transform.localScale = baseScale * Mathf.Lerp(0.2f, 1.15f, k);
                SetGhostAlpha(Mathf.Lerp(0.55f, 0.9f, k));
                yield return null;
            }

            t = 0f;
            while (t < 0.35f)
            {
                t += Time.deltaTime;
                float k = Mathf.Clamp01(t / 0.35f);
                ghost.transform.localScale = baseScale * Mathf.Lerp(1.15f, 1f, k);
                SetGhostAlpha(Mathf.Lerp(0.9f, 0f, k));
                yield return null;
            }

            ghost.SetActive(false);
            showing = false;
            buildRoutine = null;
        }

        private IEnumerator FadeTo(float target, float duration)
        {
            float start = currentAlpha;
            float t = 0f;
            while (t < duration)
            {
                t += Time.deltaTime;
                SetGhostAlpha(Mathf.Lerp(start, target, t / duration));
                yield return null;
            }
            SetGhostAlpha(target);
        }

        private void SetGhostBaseColor(Color color)
        {
            ghostColor = color;
            SetGhostAlpha(currentAlpha);
        }

        private void SetGhostAlpha(float alpha)
        {
            currentAlpha = alpha;
            for (int i = 0; i < ghostMaterials.Count; i++)
            {
                if (ghostMaterials[i] == null) continue;
                Color c = ghostColor;
                c.a = alpha;
                ghostMaterials[i].color = c;
            }
        }

        public static Material CreateGhostMaterial(Color color)
        {
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.SetFloat("_Surface", 1f);
            mat.SetFloat("_SrcBlend", (float)BlendMode.SrcAlpha);
            mat.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
            mat.SetFloat("_ZWrite", 0f);
            mat.renderQueue = 3000;
            mat.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            mat.color = color;
            mat.SetFloat("_Smoothness", 0.6f);
            return mat;
        }
    }
}
