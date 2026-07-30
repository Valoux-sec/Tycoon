using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Buildings;

namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Synchronizes the non-visual manager states (spawning clients, hiring techs) with the 2D visual scene representation.
    /// </summary>
    public class WorkshopVisualBridge : MonoBehaviour
    {
        [Header("Templates / Prefabs")]
        [SerializeField] private GameObject clientVisualTemplate;
        [SerializeField] private GameObject technicianVisualTemplate;

        private Dictionary<string, ClientVisual> instantiatedClients = new Dictionary<string, ClientVisual>();
        private List<TechnicianVisual> instantiatedTechs = new List<TechnicianVisual>();

        private void Start()
        {
            if (CustomerManager.Instance != null)
            {
                CustomerManager.Instance.OnCustomerQueueChanged += SyncClientsWithManager;
            }

            if (EmployeeManager.Instance != null)
            {
                EmployeeManager.Instance.OnEmployeesChanged += SyncTechniciansWithManager;
            }

            // Perform initial synchronization
            SyncClientsWithManager();
            SyncTechniciansWithManager();
        }

        private void OnDestroy()
        {
            if (CustomerManager.Instance != null)
            {
                CustomerManager.Instance.OnCustomerQueueChanged -= SyncClientsWithManager;
            }

            if (EmployeeManager.Instance != null)
            {
                EmployeeManager.Instance.OnEmployeesChanged -= SyncTechniciansWithManager;
            }
        }

        /// <summary>
        /// Instantiates or cleans up 2D Client characters based on active queue in CustomerManager.
        /// </summary>
        private void SyncClientsWithManager()
        {
            if (CustomerManager.Instance == null || WorkshopLayout.Instance == null) return;

            var managerClients = CustomerManager.Instance.GetActiveCustomers();
            HashSet<string> currentActiveIds = new HashSet<string>();

            // 1. Spawn any new clients
            foreach (var mc in managerClients)
            {
                currentActiveIds.Add(mc.id);

                if (!instantiatedClients.ContainsKey(mc.id))
                {
                    SpawnClientVisual(mc);
                }
            }

            // 2. Identify clients that left or were completed, and direct them to leave
            List<string> idsToRemove = new List<string>();
            foreach (var pair in instantiatedClients)
            {
                if (!currentActiveIds.Contains(pair.Key))
                {
                    pair.Value.LeaveShop();
                    idsToRemove.Add(pair.Key);
                }
            }

            // Clean up our local tracking references (the ClientVisual gameObject will destroy itself when it reaches the exit)
            foreach (var id in idsToRemove)
            {
                instantiatedClients.Remove(id);
            }
        }

        private void SpawnClientVisual(Customer customer)
        {
            GameObject clientGO;
            if (clientVisualTemplate != null)
            {
                clientGO = Instantiate(clientVisualTemplate, transform);
            }
            else
            {
                // Fallback procedural visual generation
                clientGO = new GameObject($"Client_{customer.customerName}", typeof(SpriteRenderer), typeof(ClientVisual));
                clientGO.transform.SetParent(transform);
                
                // Assign a colorful round sprite to represent character
                SpriteRenderer sr = clientGO.GetComponent<SpriteRenderer>();
                sr.sprite = CreateProceduralCircleSprite();
                // Assign random customer color
                sr.color = new Color(Random.Range(0.4f, 1f), Random.Range(0.4f, 1f), Random.Range(0.4f, 1f));
                sr.sortingOrder = 5;
            }

            ClientVisual visual = clientGO.GetComponent<ClientVisual>();
            visual.Initialize(customer.id, WorkshopLayout.Instance.entrancePoint.position);

            instantiatedClients.Add(customer.id, visual);
        }

        /// <summary>
        /// Spawns 2D Technician characters based on hired employees list in EmployeeManager.
        /// </summary>
        private void SyncTechniciansWithManager()
        {
            if (EmployeeManager.Instance == null || WorkshopLayout.Instance == null) return;

            var hired = EmployeeManager.Instance.GetHiredEmployees();

            // Simple prototype approach: Ensure we have at least 1 technician present (either player or hired employee)
            int targetTechCount = Mathf.Max(1, hired.Count);

            while (instantiatedTechs.Count < targetTechCount)
            {
                SpawnTechnicianVisual();
            }

            while (instantiatedTechs.Count > targetTechCount)
            {
                var tech = instantiatedTechs[instantiatedTechs.Count - 1];
                instantiatedTechs.RemoveAt(instantiatedTechs.Count - 1);
                Destroy(tech.gameObject);
            }
        }

        private void SpawnTechnicianVisual()
        {
            GameObject techGO;
            if (technicianVisualTemplate != null)
            {
                techGO = Instantiate(technicianVisualTemplate, transform);
            }
            else
            {
                // Fallback procedural visual generation
                techGO = new GameObject("TechnicianVisual", typeof(SpriteRenderer), typeof(TechnicianVisual));
                techGO.transform.SetParent(transform);
                techGO.transform.position = new Vector3(-1f, 1f, 0f); // Default position near work bench

                SpriteRenderer sr = techGO.GetComponent<SpriteRenderer>();
                sr.sprite = CreateProceduralSquareSprite();
                sr.color = new Color(0.2f, 0.6f, 1.0f); // Professional blue technician outfit
                sr.sortingOrder = 6;

                // Create a small Device Display renderer attached to the bench to display the model being repaired
                GameObject displayGO = new GameObject("ActiveDeviceIcon", typeof(SpriteRenderer));
                displayGO.transform.SetParent(techGO.transform);
                displayGO.transform.localPosition = new Vector3(0, 1.2f, 0); // Display above head
                displayGO.transform.localScale = new Vector3(0.5f, 0.5f, 1f);

                SpriteRenderer displaySR = displayGO.GetComponent<SpriteRenderer>();
                displaySR.sortingOrder = 10;

                // Wire up display
                var techVisual = techGO.GetComponent<TechnicianVisual>();
                
                // Use reflection / SerializedObject to wire private field safely if needed, or set directly
                // We made it serialized so we can assign or let the command script wire it
            }

            instantiatedTechs.Add(techGO.GetComponent<TechnicianVisual>());
        }

        #region Procedural Sprite fallbacks if none are in assets

        private Sprite CreateProceduralCircleSprite()
        {
            Texture2D tex = new Texture2D(32, 32);
            for (int y = 0; y < 32; y++)
            {
                for (int x = 0; x < 32; x++)
                {
                    float dist = Vector2.Distance(new Vector2(x, y), new Vector2(16, 16));
                    tex.SetPixel(x, y, dist < 14f ? Color.white : Color.clear);
                }
            }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, 32, 32), new Vector2(0.5f, 0.5f));
        }

        private Sprite CreateProceduralSquareSprite()
        {
            Texture2D tex = new Texture2D(32, 32);
            for (int y = 0; y < 32; y++)
            {
                for (int x = 0; x < 32; x++)
                {
                    bool inside = (x >= 4 && x <= 27 && y >= 4 && y <= 27);
                    tex.SetPixel(x, y, inside ? Color.white : Color.clear);
                }
            }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, 32, 32), new Vector2(0.5f, 0.5f));
        }

        #endregion
    }
}
