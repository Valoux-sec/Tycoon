using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using ElectronicsRepairTycoon.Data;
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

        private void Update()
        {
            if (ghost != null && showing && buildRoutine == null)
            {
                Vector3 p = ghost.transform.position;
                ghost.transform.position = new Vector3(p.x, 0f, p.z);
            }
        }

        public void Show(WorkbenchDef def)
        {
            if (buildRoutine != null)
            {
                StopCoroutine(buildRoutine);
                buildRoutine = null;
            }

            if (ghost == null)
            {
                ghost = ModelGenerator.CreateDetailedBench(gameObject, 1f + (def.level - 1) * 0.1f);
                ghost.name = "GhostPreview";
                ghostMaterials.Clear();
                foreach (var r in ghost.GetComponentsInChildren<Renderer>())
                {
                    var mat = CreateGhostMaterial(new Color(0.25f, 0.9f, 1f, 0.55f));
                    ghostMaterials.Add(mat);
                    r.material = mat;
                }
            }

            ghost.transform.position = new Vector3(def.placementPosition.x, 0f, def.placementPosition.z);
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
            if (ghost != null) ghost.SetActive(false);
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

        private void SetGhostAlpha(float alpha)
        {
            currentAlpha = alpha;
            for (int i = 0; i < ghostMaterials.Count; i++)
            {
                if (ghostMaterials[i] == null) continue;
                Color c = ghostMaterials[i].color;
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
