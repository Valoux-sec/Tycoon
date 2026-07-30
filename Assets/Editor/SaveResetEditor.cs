using UnityEngine;
using UnityEditor;
using ElectronicsRepairTycoon.Save;

namespace ElectronicsRepairTycoon.EditorTools
{
    /// <summary>
    /// Provides editor utilities for managing the game's save file.
    /// </summary>
    public static class SaveResetEditor
    {
        [MenuItem("Tools/Tycoon/Delete Save File")]
        public static void DeleteSaveFile()
        {
            bool confirm = EditorUtility.DisplayDialog(
                "Delete Save File",
                "Are you sure you want to delete your current save file? This cannot be undone.",
                "Delete",
                "Cancel"
            );

            if (confirm)
            {
                SaveManager.DeleteSave();
            }
            else
            {
                Debug.Log("[SaveResetEditor] Save deletion cancelled.");
            }
        }
    }
}
