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

        string buildScriptPath = Path.Combine(path, "build.gradle");
        if (!File.Exists(buildScriptPath)) return;

        string buildScript = File.ReadAllText(buildScriptPath);
        if (buildScript.Contains(PatchMarker)) return;

        string patch = Environment.NewLine +
            "// Freebuff Kotlin duplicate-class fix" + Environment.NewLine +
            "allprojects {" + Environment.NewLine +
            "    configurations.all {" + Environment.NewLine +
            "        exclude group: 'org.jetbrains.kotlin', module: 'kotlin-stdlib-jdk7'" + Environment.NewLine +
            "        exclude group: 'org.jetbrains.kotlin', module: 'kotlin-stdlib-jdk8'" + Environment.NewLine +
            "        resolutionStrategy.force 'org.jetbrains.kotlin:kotlin-stdlib:" + KotlinStdlibVersion + "'" + Environment.NewLine +
            "    }" + Environment.NewLine +
            "}" + Environment.NewLine;

        try
        {
            File.AppendAllText(buildScriptPath, patch);
        }
        catch (Exception exception)
        {
            Debug.LogError($"Could not patch the generated Android Gradle project: {exception.Message}");
        }
    }
}
