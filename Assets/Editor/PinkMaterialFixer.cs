using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

public static class PinkMaterialFixer
{
    [MenuItem("Tools/Convertir les matériaux roses en URP")]
    public static void ConvertPinkMaterials()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.LogWarning("[Dbg][Mat] Conversion impossible en Play Mode.");
            return;
        }

        var urpLit = Shader.Find("Universal Render Pipeline/Lit");
        var urpParticleUnlit = Shader.Find("Universal Render Pipeline/Particles/Unlit");
        var urpUnlit = Shader.Find("Universal Render Pipeline/Unlit");
        if (urpLit == null)
        {
            Debug.LogError("[Dbg][Mat] Shader URP/Lit introuvable (Universal Render Pipeline installé ?).");
            return;
        }

        int converted = 0;
        var guids = AssetDatabase.FindAssets("t:Material", new[] { "Assets" });
        foreach (var guid in guids)
        {
            var path = AssetDatabase.GUIDToAssetPath(guid);
            var material = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (material == null || !IsPink(material)) continue;

            Convert(material, urpLit, urpParticleUnlit ?? urpUnlit);
            EditorUtility.SetDirty(material);
            Debug.Log("[Dbg][Mat] Converti : " + path);
            converted++;
        }

        AssetDatabase.SaveAssets();
        Debug.Log("[Dbg][Mat] " + converted + " matériau(x) rose(s) converti(s) en URP.");
    }

    private static bool IsPink(Material material)
    {
        var shader = material.shader;
        if (shader == null) return true;
        var name = shader.name;
        if (name == "Hidden/InternalErrorShader"
            || name == "Standard"
            || name.StartsWith("Legacy Shaders/")
            || name.StartsWith("HDRP/")
            || name.Contains("Autodesk Interactive"))
            return true;

        var shaderPath = AssetDatabase.GetAssetPath(shader);
        if (string.IsNullOrEmpty(shaderPath) || !shaderPath.EndsWith(".shader"))
            return false;
        var source = System.IO.File.ReadAllText(shaderPath);
        return source.Contains("#pragma surface");
    }

    private static void Convert(Material material, Shader urpLit, Shader urpUnlit)
    {
        var sourceShaderName = material.shader != null ? material.shader.name : string.Empty;
        bool isUnlit = sourceShaderName.Contains("Unlit")
            || material.name.Contains("Particle")
            || material.name.Contains("Exhaust")
            || material.name.Contains("Steam");

        var baseMap = GetTexture(material, "_BaseMap", "_MainTex", "_BaseColorMap");
        var baseColor = GetColor(material, "_BaseColor", "_Color", Color.white);
        float metallic = material.HasProperty("_Metallic") ? material.GetFloat("_Metallic") : 0f;
        float smoothness = material.HasProperty("_Smoothness") ? material.GetFloat("_Smoothness")
            : material.HasProperty("_Glossiness") ? material.GetFloat("_Glossiness") : 0.35f;
        bool transparent = baseColor.a < 0.999f;

        Texture emissionMap = material.HasProperty("_EmissionMap") ? material.GetTexture("_EmissionMap") : null;
        Color emissionColor = material.HasProperty("_EmissionColor") ? material.GetColor("_EmissionColor") : Color.black;
        bool emissive = emissionMap != null || emissionColor.maxColorComponent > 0.01f;

        material.shader = isUnlit ? urpUnlit : urpLit;

        if (baseMap != null && material.HasProperty("_BaseMap"))
            material.SetTexture("_BaseMap", baseMap);
        if (material.HasProperty("_BaseColor"))
            material.SetColor("_BaseColor", baseColor);

        if (!isUnlit)
        {
            if (material.HasProperty("_Metallic"))
                material.SetFloat("_Metallic", metallic);
            if (material.HasProperty("_Smoothness"))
                material.SetFloat("_Smoothness", smoothness);

            if (emissive)
            {
                if (emissionMap != null && material.HasProperty("_EmissionMap"))
                    material.SetTexture("_EmissionMap", emissionMap);
                if (material.HasProperty("_EmissionColor"))
                    material.SetColor("_EmissionColor", emissionColor);
                material.EnableKeyword("_EMISSION");
            }
            else
            {
                material.DisableKeyword("_EMISSION");
            }
        }

        ApplySurface(material, transparent);
    }

    private static Texture GetTexture(Material material, params string[] names)
    {
        foreach (var name in names)
        {
            if (!material.HasProperty(name)) continue;
            var texture = material.GetTexture(name);
            if (texture != null) return texture;
        }
        return null;
    }

    private static Color GetColor(Material material, string primary, string fallback, Color defaultColor)
    {
        if (material.HasProperty(primary)) return material.GetColor(primary);
        if (material.HasProperty(fallback)) return material.GetColor(fallback);
        return defaultColor;
    }

    private static void ApplySurface(Material material, bool transparent)
    {
        if (material.HasProperty("_Surface"))
            material.SetFloat("_Surface", transparent ? 1f : 0f);

        if (transparent)
        {
            if (material.HasProperty("_SrcBlend"))
                material.SetFloat("_SrcBlend", (float)BlendMode.SrcAlpha);
            if (material.HasProperty("_DstBlend"))
                material.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
            if (material.HasProperty("_ZWrite"))
                material.SetFloat("_ZWrite", 0f);
            material.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            material.EnableKeyword("_BLENDMODE_ALPHA");
            material.renderQueue = 3000;
        }
        else
        {
            material.DisableKeyword("_SURFACE_TYPE_TRANSPARENT");
            material.DisableKeyword("_BLENDMODE_ALPHA");
            if (material.HasProperty("_ZWrite"))
                material.SetFloat("_ZWrite", 1f);
            material.renderQueue = -1;
        }
    }
}
