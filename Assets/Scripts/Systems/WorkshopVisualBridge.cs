using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Utils;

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
                clientGO = new GameObject($"Client_{customer.customerName}", typeof(ClientVisual));
                clientGO.transform.SetParent(transform);

                var model = ModelGenerator.CreateChibiCharacter(false);
                model.transform.SetParent(clientGO.transform);
                model.transform.localPosition = new Vector3(0, -0.06f, 0);
                model.transform.localScale = Vector3.one * 1.2f;

                var anim = clientGO.AddComponent<CharacterAnimator3D>();
                anim.Speed = 1f;
                anim.State = CharAnimState.Walk;

                var clientVis = clientGO.GetComponent<ClientVisual>();
                clientVis.SetAnimator(anim);
            }

            ClientVisual visual = clientGO.GetComponent<ClientVisual>();
            visual.Initialize(customer.id, WorkshopLayout.Instance.entrancePoint.position);

            clientGO.AddComponent<OcclusionTarget>();
            if (OcclusionManager.Instance != null)
                OcclusionManager.Instance.RegisterTarget(clientGO.transform);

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
                techGO = new GameObject("TechnicianVisual", typeof(TechnicianVisual));
                techGO.transform.SetParent(transform);
                // Calculate unique position for this technician based on existing techs
                Vector3 spawnPosition = CalculateTechnicianSpawnPosition();
                techGO.transform.position = spawnPosition;

                var model = ModelGenerator.CreateChibiCharacter(true);
                model.transform.SetParent(techGO.transform);
                model.transform.localPosition = new Vector3(0, -0.06f, 0);
                model.transform.localScale = Vector3.one * 1.2f;

                var anim = techGO.AddComponent<CharacterAnimator3D>();
                var techVis = techGO.GetComponent<TechnicianVisual>();
                techVis.SetAnimator(anim);
            }

            instantiatedTechs.Add(techGO.GetComponent<TechnicianVisual>());
            techGO.AddComponent<OcclusionTarget>();
            if (OcclusionManager.Instance != null)
                OcclusionManager.Instance.RegisterTarget(techGO.transform);
        }

        private Vector3 CalculateTechnicianSpawnPosition()
        {
            // Start with a base position
            Vector3 basePosition = new Vector3(-1f, 0, 1f);
            
            // Calculate a unique offset for each new technician
            int techCount = instantiatedTechs.Count;
            if (techCount > 0)
            {
                // Calculate offset based on how many technicians exist
                // Each new tech moves further away from the base position
                float offsetX = techCount * 0.8f; // Move 0.8 units right for each new tech
                return basePosition + Vector3.right * offsetX;
            }
            
            return basePosition;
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
