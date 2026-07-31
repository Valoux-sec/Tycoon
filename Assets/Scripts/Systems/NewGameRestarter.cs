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
            SceneManager.LoadScene(SceneManager.GetActiveScene().buildIndex);
        }
    }
}
