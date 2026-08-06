using UnityEngine;
using System.Collections;
using System.Collections.Generic;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Buildings;

namespace ElectronicsRepairTycoon.Systems
{
    public enum ClientVisualState
    {
        Walking,
        Waiting,
        Repairing,
        Leaving
    }

    public class ClientVisual : MonoBehaviour
    {
        [Header("State & Config")]
        [SerializeField] private float speed = 3.0f;
        [SerializeField] private float fadeOutDuration = 0.5f;
        [SerializeField] private float patienceThreshold = 0.3f;
        [SerializeField] private float seatApproachDistance = 0.55f;
        [SerializeField] private float turnSpeed = 540f;

        private string customerId;
        private ClientVisualState currentState = ClientVisualState.Walking;
        private Vector3 targetDestination;
        private bool isDestroying = false;
        private bool hasArrived; // prevents OnArrivedAtDestination re-entry
        private CharacterAnimator3D animator;
        private Renderer[] childRenderers;
        private Transform occupiedSeat; // which seat the client is sitting on
        private Transform pendingSeat; // seat being walked to, sat on upon arrival
        private Transform occupiedQueuePos; // which queue position the client is standing at
        private bool isQueued; // true when waiting in queue (not at counter yet)
        private bool headingToCheckout; // walking to the counter to pay for a finished repair

        public string CustomerId => customerId;
        public ClientVisualState CurrentState => currentState;
        public bool IsQueued => isQueued;

        // Tracks customers that have arrived at the counter/waiting area and are ready for service.
        public static readonly HashSet<string> CustomersAtCounter = new HashSet<string>();

        public static void ResetCounterRegistry()
        {
            CustomersAtCounter.Clear();
        }

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
        }

        private void Awake()
        {
            childRenderers = GetComponentsInChildren<Renderer>(true);
        }

        public void Initialize(string customerId, Vector3 spawnPos)
        {
            this.customerId = customerId;
            spawnPos.y = 0f;
            transform.position = spawnPos;
            childRenderers = GetComponentsInChildren<Renderer>(true);
            Debug.Log($"[Dbg][Client] {customerId} Initialize() at {spawnPos}");

            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();

            if (WorkshopLayout.Instance == null) return;

            // A customer whose repair was already finished before the save must go
            // straight to the counter to pay, not back into the queue.
            var restoredCustomer = CustomerManager.Instance != null ? CustomerManager.Instance.GetCustomerById(customerId) : null;
            if (restoredCustomer != null && restoredCustomer.isCheckoutPending)
            {
                headingToCheckout = true;
                Debug.Log($"[Dbg][Client] {customerId} restored with pending checkout, walking to counter");
                SetDestination(GetCheckoutPosition(), ClientVisualState.Walking);
                return;
            }

            // A customer whose repair was restored must not be sent back into the queue.
            if (!Building.IsCustomerInRepair(customerId) && IsTechnicianBusy())
            {
                Transform queuePos = WorkshopLayout.Instance.OccupyNextFreeQueue();
                if (queuePos != null)
                {
                    isQueued = true;
                    occupiedQueuePos = queuePos;
                    Debug.Log($"[Dbg][Client] {customerId} queued at {queuePos.name} (pos {queuePos.position})");
                    SetDestination(queuePos.position, ClientVisualState.Walking);
                    return;
                }
                // Queue full — go to counter anyway (will wait on seat)
                Debug.Log($"[Dbg][Client] {customerId} queue full, going to counter anyway");
            }

            Debug.Log($"[Dbg][Client] {customerId} walking to counter {WorkshopLayout.Instance.counterPoint.position}");
            SetDestination(WorkshopLayout.Instance.counterPoint.position, ClientVisualState.Walking);
        }

        /// <summary>Returns true only when every staffed bench is already occupied.</summary>
        private bool IsTechnicianBusy()
        {
            var buildings = FindObjectsByType<Building>(FindObjectsInactive.Exclude);
            if (buildings == null || buildings.Length == 0) return false;

            int staffedBenches = 0;
            int busyStaffedBenches = 0;
            var hiredEmployees = EmployeeManager.Instance?.GetHiredEmployees();

            foreach (var building in buildings)
            {
                if (building == null || !building.IsUnlocked) continue;

                string employeeId = EmployeeManager.Instance?.GetEmployeeAssignedToBench(building.BuildingId);
                if (string.IsNullOrEmpty(employeeId))
                    employeeId = building.AssignedEmployeeId;

                bool staffed = employeeId == "free_agent"
                    ? hiredEmployees == null || hiredEmployees.Count == 0
                    : !string.IsNullOrEmpty(employeeId) && hiredEmployees != null &&
                      hiredEmployees.Exists(employee => employee != null && employee.id == employeeId);
                if (!staffed) continue;

                staffedBenches++;
                if (building.ActiveJob != null)
                    busyStaffedBenches++;
            }

            return staffedBenches > 0 && busyStaffedBenches >= staffedBenches;
        }

        /// <summary>Called by WorkshopVisualBridge when it's this client's turn.</summary>
        public void AdvanceToCounter()
        {
            if (!isQueued) return;

            Debug.Log($"[Dbg][Client] {customerId} AdvanceToCounter()");
            isQueued = false;
            if (occupiedQueuePos != null && WorkshopLayout.Instance != null)
            {
                WorkshopLayout.Instance.ReleaseQueue(occupiedQueuePos);
                occupiedQueuePos = null;
            }
            if (WorkshopLayout.Instance != null)
                SetDestination(WorkshopLayout.Instance.counterPoint.position, ClientVisualState.Walking);
        }

        private void Update()
        {
            if (isDestroying) return;

            // A finished repair marks the customer as awaiting checkout: walk to the
            // counter to pay. The seat frees up immediately so intake capacity recovers
            // while the payment is being collected.
            var currentCustomer = CustomerManager.Instance != null ? CustomerManager.Instance.GetCustomerById(customerId) : null;
            if (currentCustomer != null && currentCustomer.isCheckoutPending && !headingToCheckout && !isQueued)
            {
                headingToCheckout = true;
                if (occupiedSeat != null && WorkshopLayout.Instance != null)
                {
                    WorkshopLayout.Instance.ReleaseSeat(occupiedSeat);
                    occupiedSeat = null;
                }
                if (occupiedQueuePos != null && WorkshopLayout.Instance != null)
                {
                    WorkshopLayout.Instance.ReleaseQueue(occupiedQueuePos);
                    occupiedQueuePos = null;
                }
                pendingSeat = null;
                Debug.Log($"[Dbg][Client] {customerId} repair done, walking to counter to pay");
                SetDestination(GetCheckoutPosition(), ClientVisualState.Walking);
            }

            if (!isQueued && currentState == ClientVisualState.Waiting && !string.IsNullOrEmpty(customerId))
                CustomersAtCounter.Add(customerId);

            TryTakeFreeSeat();

            float step = speed * Time.deltaTime;
            Vector3 before = transform.position;
            transform.position = Vector3.MoveTowards(before, targetDestination, step);
            FaceMoveDirection(transform.position - before);

            float dist = Vector3.Distance(transform.position, targetDestination);
            if (dist < 0.1f && !hasArrived)
            {
                hasArrived = true;
                OnArrivedAtDestination();
            }
            else if (dist >= 0.1f)
            {
                hasArrived = false;
            }

            UpdatePatienceVisuals();
        }

        private void SetDestination(Vector3 dest, ClientVisualState nextState)
        {
            dest.y = 0f;
            targetDestination = dest;
            hasArrived = false;
            SetAnimState(nextState);
        }

        /// <summary>Spot just in front of the counter desk where the client stands to pay.</summary>
        private Vector3 GetCheckoutPosition()
        {
            if (WorkshopLayout.Instance == null || WorkshopLayout.Instance.counterPoint == null)
                return transform.position;
            Vector3 pos = WorkshopLayout.Instance.counterPoint.position;
            pos.y = 0f;
            return pos + new Vector3(0f, 0f, -0.9f);
        }

        /// <summary>Turns the character toward its movement direction (the model faces its local +Z).</summary>
        private void FaceMoveDirection(Vector3 delta)
        {
            delta.y = 0f;
            if (delta.sqrMagnitude < 0.000001f) return;
            transform.rotation = Quaternion.RotateTowards(
                transform.rotation,
                Quaternion.LookRotation(delta.normalized, Vector3.up),
                turnSpeed * Time.deltaTime);
        }

        private void SetAnimState(ClientVisualState visState)
        {
            currentState = visState;
            if (animator == null) return;

            switch (visState)
            {
                case ClientVisualState.Walking:
                case ClientVisualState.Leaving:
                    animator.State = CharAnimState.Walk;
                    break;
                case ClientVisualState.Waiting:
                    animator.State = CharAnimState.Sit;
                    break;
                case ClientVisualState.Repairing:
                    animator.State = CharAnimState.Idle;
                    break;
            }
        }

        private void OnArrivedAtDestination()
        {
            Debug.Log($"[Dbg][Client] {customerId} arrived (state={currentState}, isQueued={isQueued}, dest={targetDestination})");
            if (currentState == ClientVisualState.Walking)
            {
                // Arrived at the counter to pay: stand and wait for the checkout to finish.
                if (headingToCheckout)
                {
                    currentState = ClientVisualState.Waiting;
                    if (animator != null) animator.State = CharAnimState.Idle;
                    if (!string.IsNullOrEmpty(customerId))
                        CustomersAtCounter.Add(customerId);
                    Debug.Log($"[Dbg][Client] {customerId} at counter awaiting checkout");
                    return;
                }

                // If queued, client just arrived at queue position — stay standing (not sitting)
                if (isQueued)
                {
                    currentState = ClientVisualState.Waiting;
                    if (animator != null) animator.State = CharAnimState.Idle;
                    return;
                }

                // Reached the seat approach point → actually sit down on the chair
                if (pendingSeat != null)
                {
                    SitOnSeat(pendingSeat);
                    return;
                }

                // Not queued = arrived at counter → go sit on a seat
                Transform seat = null;
                if (WorkshopLayout.Instance != null)
                    seat = WorkshopLayout.Instance.OccupyNextFreeSeat();
                bool isRealSeat = seat != null && WorkshopLayout.Instance != null
                    && seat != WorkshopLayout.Instance.counterPoint;
                if (isRealSeat)
                {
                    occupiedSeat = seat;
                    pendingSeat = seat;
                    Vector3 approach = seat.position + seat.forward * seatApproachDistance;
                    Debug.Log($"[Dbg][Client] {customerId} walking to seat {seat.name} approach {approach}");
                    SetDestination(approach, ClientVisualState.Walking);
                }
                else
                {
                    // No seat available: stand and wait at the counter.
                    targetDestination = transform.position;
                    currentState = ClientVisualState.Waiting;
                    if (animator != null) animator.State = CharAnimState.Idle;
                    if (!string.IsNullOrEmpty(customerId))
                        CustomersAtCounter.Add(customerId);
                }
            }
            else if (currentState == ClientVisualState.Waiting && !isQueued)
            {
                // Client has reached a waiting seat/counter area and is ready for service.
                if (!string.IsNullOrEmpty(customerId))
                    CustomersAtCounter.Add(customerId);
                Debug.Log($"[Dbg][Client] {customerId} seated at counter, CustomersAtCounter now contains {customerId}: {CustomersAtCounter.Contains(customerId)}");
            }
            else if (currentState == ClientVisualState.Leaving)
            {
                isDestroying = true;
                pendingSeat = null;
                // Release any slot not already released by LeaveShop()
                if (occupiedSeat != null && WorkshopLayout.Instance != null)
                {
                    WorkshopLayout.Instance.ReleaseSeat(occupiedSeat);
                    occupiedSeat = null;
                }
                if (occupiedQueuePos != null && WorkshopLayout.Instance != null)
                {
                    WorkshopLayout.Instance.ReleaseQueue(occupiedQueuePos);
                    occupiedQueuePos = null;
                }
                Debug.Log($"[Dbg][Client] {customerId} leaving shop, fading out");
                StartCoroutine(FadeOutAndDestroy());
            }
        }

        /// <summary>
        /// A client standing at the counter (they arrived while every seat was taken)
        /// sits down as soon as a seat frees up, instead of standing until they leave.
        /// </summary>
        private void TryTakeFreeSeat()
        {
            if (isQueued || isDestroying || headingToCheckout) return;
            if (currentState != ClientVisualState.Waiting || occupiedSeat != null || pendingSeat != null) return;
            if (WorkshopLayout.Instance == null || WorkshopLayout.Instance.GetFreeSeatCount() <= 0) return;

            Transform seat = WorkshopLayout.Instance.OccupyNextFreeSeat();
            if (seat == null) return;
            occupiedSeat = seat;
            pendingSeat = seat;
            Vector3 approach = seat.position + seat.forward * seatApproachDistance;
            Debug.Log($"[Dbg][Client] {customerId} took freed seat {seat.name}, walking to approach {approach}");
            SetDestination(approach, ClientVisualState.Walking);
        }

        /// <summary>Snaps the client onto the chair (aligned with the seat) and plays the sitting pose.</summary>
        private void SitOnSeat(Transform seat)
        {
            Vector3 pos = seat.position;
            pos.y = 0f;
            transform.position = pos;
            transform.rotation = Quaternion.LookRotation(seat.forward, Vector3.up);
            targetDestination = pos;
            pendingSeat = null;
            currentState = ClientVisualState.Waiting;
            if (animator != null) animator.State = CharAnimState.Sit;
            if (!string.IsNullOrEmpty(customerId))
                CustomersAtCounter.Add(customerId);
            Debug.Log($"[Dbg][Client] {customerId} sat on {seat.name} at {pos}");
        }

        private System.Collections.IEnumerator FadeOutAndDestroy()
        {
            float fadeSpeed = 1.0f / fadeOutDuration;
            
            if (childRenderers == null || childRenderers.Length == 0)
            {
                Destroy(gameObject);
                yield break;
            }
            
            // Store original colors for each child renderer
            Color[] originalColors = new Color[childRenderers.Length];
            Material[] instanceMats = new Material[childRenderers.Length];
            for (int i = 0; i < childRenderers.Length; i++)
            {
                if (childRenderers[i] != null)
                {
                    instanceMats[i] = childRenderers[i].material;
                    originalColors[i] = instanceMats[i].color;
                }
            }
            
            while (instanceMats[0] != null && instanceMats[0].color.a > 0)
            {
                for (int i = 0; i < instanceMats.Length; i++)
                {
                    if (instanceMats[i] != null)
                    {
                        Color c = instanceMats[i].color;
                        c.a -= fadeSpeed * Time.deltaTime;
                        instanceMats[i].color = c;
                    }
                }
                yield return null;
            }
            
            Destroy(gameObject);
        }

        private int GetQueueIndex()
        {
            if (CustomerManager.Instance == null) return -1;
            var list = CustomerManager.Instance.GetActiveCustomers();
            return list.FindIndex(c => c.id == customerId);
        }

        private void UpdatePatienceVisuals()
        {
            if (CustomerManager.Instance == null) return;
            var customer = CustomerManager.Instance.GetCustomerById(customerId);

            if (customer != null)
            {
                // Don't update patience visuals while client is queued (they're just waiting in line)
                if (isQueued) return;

                // Only re-assert the sitting pose for a client actually seated on a chair.
                if (occupiedSeat == null || pendingSeat != null) return;

                if (currentState == ClientVisualState.Waiting || currentState == ClientVisualState.Repairing)
                {
                    float t = customer.satisfaction;
                    if (t < patienceThreshold && animator != null)
                        animator.State = CharAnimState.Sit;
                }
            }
            else
            {
                if (currentState != ClientVisualState.Leaving && WorkshopLayout.Instance != null)
                {
                    var exitPoint = WorkshopLayout.Instance.GetClientExitPoint();
                    if (exitPoint != null)
                        SetDestination(exitPoint.position, ClientVisualState.Leaving);
                }
            }
        }

        public void LeaveShop()
        {
            if (!string.IsNullOrEmpty(customerId))
                CustomersAtCounter.Remove(customerId);

            if (WorkshopLayout.Instance != null)
            {
                if (occupiedSeat != null)
                {
                    WorkshopLayout.Instance.ReleaseSeat(occupiedSeat);
                    occupiedSeat = null;
                }

                if (occupiedQueuePos != null)
                {
                    WorkshopLayout.Instance.ReleaseQueue(occupiedQueuePos);
                    occupiedQueuePos = null;
                }
            }

            pendingSeat = null;
            Debug.Log($"[Dbg][Client] {customerId} LeaveShop(), waiting slot released");

            if (WorkshopLayout.Instance == null)
            {
                isDestroying = true;
                Destroy(gameObject);
                return;
            }

            var exitPoint = WorkshopLayout.Instance.GetClientExitPoint();
            if (exitPoint == null)
            {
                isDestroying = true;
                Destroy(gameObject);
                return;
            }

            SetDestination(exitPoint.position, ClientVisualState.Leaving);
        }

        private void OnDestroy()
        {
            if (!string.IsNullOrEmpty(customerId))
                CustomersAtCounter.Remove(customerId);
            Debug.Log($"[Dbg][Client] {customerId} OnDestroy(), CustomersAtCounter has {customerId}: {CustomersAtCounter.Contains(customerId)}");
        }
    }
}
