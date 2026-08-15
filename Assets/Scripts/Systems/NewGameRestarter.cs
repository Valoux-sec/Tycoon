using System.Collections;
using UnityEngine;
using UnityEngine.SceneManagement;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Save;

namespace ElectronicsRepairTycoon.Systems
{
    public class NewGameRestarter : MonoBehaviour
    {
        public void Run()
        {
            StartCoroutine(Restart());
        }

        private IEnumerator Restart()
        {
            SaveManager.DeleteSave();
            if (GameManager.Instance != null)
                Destroy(GameManager.Instance.gameObject);
            yield return null;

            // Reload the active scene. Prefer the build index (used by SaveScene/new-game flow);
            // fall back to the scene path so a scene missing from EditorBuildSettings (buildIndex -1)
            // still restarts instead of logging an error and doing nothing.
            var activeScene = SceneManager.GetActiveScene();
            if (activeScene.buildIndex >= 0)
                SceneManager.LoadScene(activeScene.buildIndex);
            else
                SceneManager.LoadScene(activeScene.path);
        }
    }
}
