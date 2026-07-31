using System.Collections;
using UnityEngine;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Managers
{
    public class GameManager : MonoBehaviour
    {
        public static GameManager Instance { get; private set; }

        [Header("System References")]
        [SerializeField] private SaveManager saveManager;
        [SerializeField] private MoneyManager moneyManager;
        [SerializeField] private TimeManager timeManager;

        public SaveManager SaveManager => saveManager;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            DontDestroyOnLoad(gameObject);

            if (saveManager == null) saveManager = GetComponentInChildren<SaveManager>();
            if (moneyManager == null) moneyManager = GetComponentInChildren<MoneyManager>();
            if (timeManager == null) timeManager = GetComponentInChildren<TimeManager>();

            if (timeManager == null)
            {
                var tmGo = new GameObject("TimeManager");
                tmGo.transform.SetParent(transform);
                timeManager = tmGo.AddComponent<TimeManager>();
            }

            if (GetComponent<WorkshopSceneBootstrap>() == null)
            {
                gameObject.AddComponent<WorkshopSceneBootstrap>();
            }
        }

        private IEnumerator Start()
        {
            // Explicit boot sequence. The environment (benches, ProgressionManager, ShopVisuals)
            // MUST exist before LoadGame runs, otherwise their LoadState is never dispatched and
            // the saved progression / active job is silently dropped.
            // EnsureInitialized is idempotent, so it is harmless if the bootstrap's own Start()
            // already ran this frame.
            var bootstrap = GetComponent<WorkshopSceneBootstrap>();
            if (bootstrap != null)
            {
                bootstrap.EnsureInitialized();
            }

            if (saveManager == null)
                yield break;

            bool loaded = saveManager.LoadGame();
            if (loaded)
                yield break;

            // A fresh profile must wait until every scene Start() has completed. The
            // New Game button naturally gets this delay because it reloads the scene;
            // without it, TechnicianVisual can be created before the runtime bench and
            // remain idle without its repair animation or progress subscription.
            yield return null;
            yield return new WaitForEndOfFrame();
            saveManager.StartFreshGame();
        }

        private void OnApplicationQuit()
        {
            if (saveManager != null)
            {
                saveManager.SaveGame();
            }
        }
    }
}
