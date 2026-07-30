using UnityEngine;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Managers
{
    /// <summary>
    /// Coordinates initialization, state flow, and loads/saves.
    /// </summary>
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

            // Dynamically locate components if they are not pre-wired in inspector
            if (saveManager == null) saveManager = GetComponentInChildren<SaveManager>();
            if (moneyManager == null) moneyManager = GetComponentInChildren<MoneyManager>();
            if (timeManager == null) timeManager = GetComponentInChildren<TimeManager>();

            // Bootstrap the workshop (sprites, data, demo) so it runs immediately at play
            if (GetComponent<WorkshopSceneBootstrap>() == null)
            {
                gameObject.AddComponent<WorkshopSceneBootstrap>();
            }
        }

        private void Start()
        {
            var bootstrap = GetComponent<WorkshopSceneBootstrap>();
            if (bootstrap != null)
            {
                bootstrap.InitializeData();
                bootstrap.Enable3D();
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
            // Auto-save on exit
            if (saveManager != null)
            {
                saveManager.SaveGame();
            }
        }
    }
}
