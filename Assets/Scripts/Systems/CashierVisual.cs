using UnityEngine;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Managers;

namespace ElectronicsRepairTycoon.Systems
{
    public enum CashierVisualState
    {
        Idle,
        Walking,
        Working
    }

    /// <summary>
    /// Visual for a hired cashier. Stands behind the counter (workshop counter point plus
    /// a per-cashier offset) and drives a DonutProgressIndicator while processing an intake.
    /// </summary>
    public class CashierVisual : MonoBehaviour
    {
        [Header("State & Config")]
        [SerializeField] private float speed = 3.5f;

        private CashierVisualState currentState = CashierVisualState.Idle;
        private Vector3 targetDestination;
        private Vector3 standPosition;
        private CharacterAnimator3D animator;
        private DonutProgressIndicator donut;

        private string cashierId;
        private Vector3 standOffset = Vector3.zero;

        public CashierVisualState CurrentState => currentState;
        public string CashierId => cashierId;

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
        }

        /// <summary>Links this visual to an employee and sets a unique stand offset so multiple cashiers don't overlap.</summary>
        public void Initialize(string empId, Vector3 offset)
        {
            cashierId = empId;
            standOffset = offset;
        }

        private void Start()
        {
            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();

            donut = gameObject.AddComponent<DonutProgressIndicator>();
            ResolveStandPosition();
        }

        private void ResolveStandPosition()
        {
            Vector3 counterPos = transform.position;
            if (WorkshopLayout.Instance != null && WorkshopLayout.Instance.counterPoint != null)
                counterPos = WorkshopLayout.Instance.counterPoint.position;
            counterPos.y = 0f;
            standPosition = counterPos + standOffset;
            standPosition.y = 0f;
            targetDestination = standPosition;
        }

        private void Update()
        {
            if (CashierManager.Instance == null) return;

            // Counter may move when the shop upgrades — re-resolve each frame.
            ResolveStandPosition();

            bool busy = CashierManager.Instance.IsCashierBusy(cashierId);
            float progress = busy ? CashierManager.Instance.GetCashierIntakeProgress(cashierId) : 0f;

            // Donut sync (transition-based logs only).
            if (busy && donut != null)
            {
                if (!donut.IsShown && !donut.IsCompleting)
                {
                    Debug.Log($"[Dbg][Donut] Cashier {cashierId} showing intake donut");
                    donut.Show();
                }
                if (donut.IsShown)
                    donut.SetProgress(Mathf.Clamp01(progress));
            }
            else if (donut != null && donut.IsShown && !donut.IsCompleting)
            {
                Debug.Log($"[Dbg][Donut] Cashier {cashierId} hiding intake donut");
                donut.HideInstantly();
            }

            float step = speed * Time.deltaTime;
            transform.position = Vector3.MoveTowards(transform.position, targetDestination, step);

            Vector3 horizontal = transform.position - targetDestination;
            horizontal.y = 0f;
            float dist = horizontal.magnitude;

            if (dist > 0.2f)
                SetState(CashierVisualState.Walking);
            else
                SetState(busy ? CashierVisualState.Working : CashierVisualState.Idle);
        }

        private void SetState(CashierVisualState newState)
        {
            bool stateChanged = currentState != newState;
            currentState = newState;
            if (stateChanged)
                Debug.Log($"[Dbg][Cashier] {cashierId} state -> {newState}");

            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();

            if (animator != null)
            {
                CharAnimState animatorState = CharAnimState.Idle;
                switch (newState)
                {
                    case CashierVisualState.Walking:
                        animatorState = CharAnimState.Walk;
                        break;
                    case CashierVisualState.Working:
                        animatorState = CharAnimState.Repair;
                        break;
                    case CashierVisualState.Idle:
                    default:
                        animatorState = CharAnimState.Idle;
                        break;
                }

                if (animator.State != animatorState)
                    animator.State = animatorState;
            }
        }
    }
}
