using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems
{
    public static class WorkshopVisualFactory
    {
        public static GameObject CreateMachineVisual(MachineDef def, Transform parent)
        {
            var go = new GameObject($"Machine_{def.id}");
            go.transform.SetParent(parent, true);
            var marker = go.AddComponent<PersistentProgressionVisual>();
            marker.SetVisualId(def.id);
            go.transform.position = def.placementPosition;
            go.transform.localScale = def.placementScale;

            var body = GameObject.CreatePrimitive(PrimitiveType.Cube);
            body.transform.SetParent(go.transform);
            body.transform.localPosition = Vector3.zero;
            body.transform.localScale = Vector3.one;
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = new Color(0.2f, 0.3f, 0.5f);
            mat.SetFloat("_Smoothness", 0.7f);
            body.GetComponent<MeshRenderer>().material = mat;

            var screen = GameObject.CreatePrimitive(PrimitiveType.Cube);
            screen.transform.SetParent(go.transform);
            screen.transform.localPosition = new Vector3(0, 0.7f, 0.3f);
            screen.transform.localScale = new Vector3(0.5f, 0.3f, 0.05f);
            var screenMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            screenMat.color = new Color(0.1f, 0.6f, 0.9f);
            screenMat.SetFloat("_Smoothness", 0.9f);
            screen.GetComponent<MeshRenderer>().material = screenMat;
            return go;
        }

        public static GameObject CreateReceptionVisual(ReceptionDef def, Transform parent)
        {
            var go = new GameObject($"Reception_{def.id}");
            go.transform.SetParent(parent, true);
            var marker = go.AddComponent<PersistentProgressionVisual>();
            marker.SetVisualId(def.id);
            go.transform.position = def.placementPosition;
            go.transform.localScale = def.placementScale;

            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.transform.SetParent(go.transform);
            cube.transform.localPosition = Vector3.zero;
            cube.transform.localScale = Vector3.one;
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = new Color(0.5f, 0.4f, 0.3f);
            mat.SetFloat("_Smoothness", 0.5f);
            cube.GetComponent<MeshRenderer>().material = mat;
            return go;
        }

        public static GameObject CreateToolVisual(ToolDef def, Transform parent)
        {
            var go = new GameObject($"Tool_{def.id}");
            go.transform.SetParent(parent, true);
            var marker = go.AddComponent<PersistentProgressionVisual>();
            marker.SetVisualId(def.id);
            go.transform.position = def.shelfPosition;
            go.transform.localScale = def.shelfScale;

            GameObject toolObj;
            string toolType = string.IsNullOrEmpty(def.visualPrefabType)
                ? "toolbox"
                : def.visualPrefabType.ToLowerInvariant();
            if (toolType.Contains("screwdriver"))
                toolObj = ModelGenerator.CreateScrewdriver();
            else if (toolType.Contains("monitor"))
                toolObj = ModelGenerator.CreateMonitor();
            else
                toolObj = ModelGenerator.CreateToolbox();

            toolObj.transform.SetParent(go.transform, false);
            toolObj.transform.localPosition = Vector3.zero;
            toolObj.transform.localRotation = Quaternion.identity;
            toolObj.transform.localScale = Vector3.one;

            var toolRenderer = toolObj.GetComponentInChildren<MeshRenderer>();
            if (toolRenderer != null)
            {
                var toolColor = new Color(0.55f, 0.55f, 0.55f);
                if (Application.isPlaying)
                {
                    toolRenderer.material.color = toolColor;
                }
                else if (toolRenderer.sharedMaterial != null)
                {
                    var editorMaterial = new Material(toolRenderer.sharedMaterial);
                    editorMaterial.name = toolRenderer.name + " [Editor Instance]";
                    editorMaterial.color = toolColor;
                    toolRenderer.sharedMaterial = editorMaterial;
                }
            }
            return go;
        }
    }
}
