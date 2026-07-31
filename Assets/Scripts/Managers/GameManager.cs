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

        private void Start()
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

            if (saveManager != null)
            {
                bool loaded = saveManager.LoadGame();
                if (!loaded)
                {
                    Debug.Log("Starting fresh game profile.");
                }
            }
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
