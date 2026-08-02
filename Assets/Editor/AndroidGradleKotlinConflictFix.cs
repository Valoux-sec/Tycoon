using System;
using System.IO;
using UnityEditor.Android;
using UnityEngine;

public sealed class AndroidGradleKotlinConflictFix : IPostGenerateGradleAndroidProject
{
    private const string KotlinStdlibVersion = "1.8.22";
    private const string PatchMarker = "// Freebuff Kotlin duplicate-class fix";

    public int callbackOrder => 1000;

    public void OnPostGenerateGradleAndroidProject(string path)
    {
        if (string.IsNullOrEmpty(path) || !Directory.Exists(path)) return;

        string patch = Environment.NewLine +
            PatchMarker + Environment.NewLine +
            "allprojects {" + Environment.NewLine +
            "    configurations.configureEach {" + Environment.NewLine +
            "        exclude group: 'org.jetbrains.kotlin', module: 'kotlin-stdlib-jdk7'" + Environment.NewLine +
            "        exclude group: 'org.jetbrains.kotlin', module: 'kotlin-stdlib-jdk8'" + Environment.NewLine +
            "        resolutionStrategy.force 'org.jetbrains.kotlin:kotlin-stdlib:" + KotlinStdlibVersion + "'" + Environment.NewLine +
            "    }" + Environment.NewLine +
            "}" + Environment.NewLine;

        try
        {
            string[] buildScripts = Directory.GetFiles(path, "build.gradle", SearchOption.AllDirectories);
            int patchedCount = 0;
            foreach (var buildScriptPath in buildScripts)
            {
                string buildScript = File.ReadAllText(buildScriptPath);
                if (buildScript.Contains(PatchMarker)) continue;
                File.AppendAllText(buildScriptPath, patch);
                patchedCount++;
            }

            Debug.Log($"[AndroidGradle] Kotlin duplicate-class patch applied to {patchedCount} Gradle file(s).");
        }
        catch (Exception exception)
        {
            Debug.LogError($"Could not patch the generated Android Gradle project: {exception.Message}");
        }
    }
}
