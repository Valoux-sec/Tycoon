using UnityEngine;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Shared plumbing for runtime character visuals: movement speed, the
    /// CharacterAnimator3D reference and the reusable DonutProgressIndicator.
    /// Concrete state machines stay in the derived classes.
    /// </summary>
    public abstract class CharacterVisualBase : MonoBehaviour
    {
        [Header("State & Config")]
        [SerializeField] protected float speed = 3.5f;

        protected CharacterAnimator3D animator;
        protected DonutProgressIndicator donut;

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
        }

        protected void ResolveAnimator()
        {
            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();
        }

        protected void CreateDonut()
        {
            donut = gameObject.AddComponent<DonutProgressIndicator>();
        }
    }
}
