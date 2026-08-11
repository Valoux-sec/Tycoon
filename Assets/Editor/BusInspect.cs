using System.IO;
using UnityEditor;
using UnityEngine;

public static class BusInspect
{
    private const string FbxPath = "Assets/BrokenVector/LowPolyCarPack/Models/Bus.fbx";
    private const string PalettePath = "Assets/BrokenVector/LowPolyCarPack/Palettes/Palette_Green.png";

    [MenuItem("Tools/Exterior/Inspect Bus FBX")]
    public static void Inspect()
    {
        string outDir = Path.Combine(Application.dataPath, "..", "Temp", "bus_inspect");
        Directory.CreateDirectory(outDir);

        var model = AssetDatabase.LoadAssetAtPath<GameObject>(FbxPath);
        if (model == null)
        {
            Debug.LogError("[Dbg][Inspect] FBX introuvable: " + FbxPath);
            return;
        }

        var instance = (GameObject)PrefabUtility.InstantiatePrefab(model);
        instance.transform.localScale = Vector3.one * 60f;
        instance.transform.position = Vector3.zero;

        var palette = AssetDatabase.LoadAssetAtPath<Texture2D>(PalettePath);
        var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
        if (mat.HasProperty("_BaseMap")) mat.SetTexture("_BaseMap", palette);
        if (mat.HasProperty("_BaseColor")) mat.SetColor("_BaseColor", Color.white);
        mat.name = "InspectPalette";
        foreach (var r in instance.GetComponentsInChildren<Renderer>(true))
            r.sharedMaterial = mat;

        Bounds combined = new Bounds();
        bool first = true;
        foreach (var r in instance.GetComponentsInChildren<Renderer>(true))
        {
            var b = r.bounds;
            if (first) { combined = b; first = false; }
            else combined.Encapsulate(b);
            Debug.Log("[Dbg][Inspect] Renderer " + r.name + " submeshes=" + r.sharedMaterials.Length +
                " bounds=" + b.size + " center=" + b.center);
        }

        Debug.Log("[Dbg][Inspect] Combined size=" + combined.size + " center=" + combined.center +
            " min=" + combined.min + " max=" + combined.max);

        string summary = string.Format(
            "size.x={0}\nsize.y={1}\nsize.z={2}\ncenter.x={3}\ncenter.y={4}\ncenter.z={5}\nmin.y={6}\nwheelOffsetY={7}",
            combined.size.x, combined.size.y, combined.size.z,
            combined.center.x, combined.center.y, combined.center.z,
            combined.min.y, -combined.min.y);
        File.WriteAllText(Path.Combine(outDir, "bounds.txt"), summary);

        var body = instance.transform.Find("Bus");
        if (body != null)
        {
            var filter = body.GetComponent<MeshFilter>();
            if (filter != null)
            {
                var mesh = filter.sharedMesh;
                Debug.Log("[Dbg][Inspect] Bus mesh vertices=" + mesh.vertexCount + " submeshes=" + mesh.subMeshCount +
                    " bounds(size)=" + mesh.bounds.size + " bounds(center)=" + mesh.bounds.center);
                for (int s = 0; s < mesh.subMeshCount; s++)
                    Debug.Log("[Dbg][Inspect] SubMesh " + s + " triangles=" + mesh.GetTriangles(s).Length);
            }
        }

        RenderAngles(instance, outDir);

        UnityEngine.Object.DestroyImmediate(instance);
        Debug.Log("[Dbg][Inspect] Capture terminée dans " + outDir);
    }

    private static void RenderAngles(GameObject target, string outDir)
    {
        var camGo = new GameObject("InspectCam");
        var cam = camGo.AddComponent<Camera>();
        cam.clearFlags = CameraClearFlags.SolidColor;
        cam.backgroundColor = new Color(0.5f, 0.55f, 0.6f);

        var lights = GameObject.FindObjectsOfType<Light>();
        foreach (var l in lights) l.enabled = false;
        var lightGo = new GameObject("InspectLight");
        var light = lightGo.AddComponent<Light>();
        light.type = LightType.Directional;
        light.transform.rotation = Quaternion.Euler(50f, -30f, 0f);

        var renderer = target.GetComponentInChildren<Renderer>();
        Bounds b = renderer != null ? renderer.bounds : new Bounds(target.transform.position, Vector3.one * 2f);
        foreach (var r in target.GetComponentsInChildren<Renderer>(true)) b.Encapsulate(r.bounds);

        float dist = b.size.magnitude * 1.6f + 1f;
        string[] names = { "front_plusX", "rear_minusX", "side_plusZ", "side_minusZ", "top" };
        Vector3[] dirs = {
            new Vector3(1f, 0f, 0f),
            new Vector3(-1f, 0f, 0f),
            new Vector3(0f, 0f, 1f),
            new Vector3(0f, 0f, -1f),
            new Vector3(0f, 1f, 0f)
        };

        for (int i = 0; i < names.Length; i++)
        {
            Vector3 center = new Vector3(b.center.x, b.center.y + b.size.y * 0.4f, b.center.z);
            camGo.transform.position = center + dirs[i] * dist;
            camGo.transform.LookAt(center + new Vector3(0f, b.size.y * 0.2f, 0f));
            cam.orthographic = true;
            cam.orthographicSize = b.size.magnitude * 0.85f;

            RenderTexture rt = new RenderTexture(1024, 1024, 24);
            cam.targetTexture = rt;
            cam.Render();
            RenderTexture.active = rt;
            var tex = new Texture2D(1024, 1024, TextureFormat.RGB24, false);
            tex.ReadPixels(new Rect(0, 0, 1024, 1024), 0, 0);
            tex.Apply();
            File.WriteAllBytes(Path.Combine(outDir, names[i] + ".png"), tex.EncodeToPNG());
            UnityEngine.Object.DestroyImmediate(tex);
            rt.Release();
            cam.targetTexture = null;
            RenderTexture.active = null;
        }

        UnityEngine.Object.DestroyImmediate(lightGo);
        UnityEngine.Object.DestroyImmediate(camGo);
    }
}
