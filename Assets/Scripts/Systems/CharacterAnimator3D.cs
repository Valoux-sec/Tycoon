using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public enum CharAnimState
    {
        Idle,
        Walk,
        Repair,
        Carry,
        Celebrate,
        Sit
    }

    /// <summary>
    /// Character animator for low-poly chibi characters with two-segment limbs.
    /// Drives shoulder/hip pivots AND elbow/knee pivots for natural articulation.
    /// Idle cycles through sub-animations: breathing → looking around → crossing arms → shifting weight.
    /// </summary>
    public class CharacterAnimator3D : MonoBehaviour
    {
        [SerializeField] private CharAnimState state = CharAnimState.Idle;
        [SerializeField] private float speed = 1f;
        [SerializeField] private float seatSurfaceHeight = 0.124f;

        // Model root (offset vertically when sitting) and its rest position
        private Transform modelRoot;
        private Vector3 modelRootOrig;
        private float hipHeightAboveRoot;

        // Body parts
        private Transform head, body, pelvis;
        // Joint pivots (shoulders & hips)
        private Transform lArm, rArm, lLeg, rLeg;
        // Second-segment pivots (elbows & knees)
        private Transform lForearm, rForearm, lCalf, rCalf;

        // Origin states
        private Vector3 headOrig, bodyOrig;
        private Quaternion headRotOrig, pelvisRotOrig;
        private Quaternion lArmRotOrig, rArmRotOrig, lLegRotOrig, rLegRotOrig;
        private Quaternion lForearmRotOrig, rForearmRotOrig, lCalfRotOrig, rCalfRotOrig;

        // Idle cycle
        private float idleCycleTimer;
        private const float IdleCycleDuration = 10f; // full cycle across 4 phases

        private float timer;

        public CharAnimState State
        {
            get => state;
            set
            {
                if (state != value)
                {
                    Debug.Log($"[Dbg][Anim] {gameObject.name}: state {state} -> {value}");
                    state = value;
                    idleCycleTimer = 0f; // reset idle cycle on state change
                }
            }
        }

        public float Speed
        {
            get => speed;
            set => speed = value;
        }

        /// <summary>Height of the seat surface the character sits on, in world units above its root.</summary>
        public float SeatSurfaceHeight
        {
            get => seatSurfaceHeight;
            set => seatSurfaceHeight = value;
        }

        private void Awake()
        {
            FindParts();
            StoreOrigins();
        }

        private void FindParts()
        {
            Transform chibiRoot = transform;
            foreach (Transform child in transform)
            {
                if (child.name == "ChibiChar")
                {
                    chibiRoot = child;
                    break;
                }
            }

            modelRoot = chibiRoot != transform ? chibiRoot : null;
            if (modelRoot != null) modelRootOrig = modelRoot.localPosition;

            foreach (Transform child in chibiRoot)
            {
                switch (child.name)
                {
                    case "Body":   body   = child; break;
                    case "Head":   head   = child; break;
                    case "Pelvis": pelvis = child; break;
                    case "ArmL":   lArm   = child; break;
                    case "ArmR":   rArm   = child; break;
                    case "LegL":   lLeg   = child; break;
                    case "LegR":   rLeg   = child; break;
                }
            }

            if (lArm != null) lForearm = lArm.Find("ForearmL");
            if (rArm != null) rForearm = rArm.Find("ForearmR");
            if (lLeg != null) lCalf = lLeg.Find("CalfL");
            if (rLeg != null) rCalf = rLeg.Find("CalfR");
        }

        private void StoreOrigins()
        {
            if (head)   { headOrig = head.localPosition; headRotOrig = head.localRotation; }
            if (body)   bodyOrig = body.localPosition;
            if (pelvis) pelvisRotOrig = pelvis.localRotation;
            if (lArm)   lArmRotOrig   = lArm.localRotation;
            if (rArm)   rArmRotOrig   = rArm.localRotation;
            if (lLeg)   lLegRotOrig   = lLeg.localRotation;
            if (rLeg)   rLegRotOrig   = rLeg.localRotation;
            if (lForearm) lForearmRotOrig = lForearm.localRotation;
            if (rForearm) rForearmRotOrig = rForearm.localRotation;
            if (lCalf)    lCalfRotOrig    = lCalf.localRotation;
            if (rCalf)    rCalfRotOrig    = rCalf.localRotation;

            hipHeightAboveRoot = lLeg != null ? lLeg.position.y - transform.position.y : 0f;
        }

        private void Update()
        {
            timer += Time.deltaTime * speed;

            if (modelRoot != null && state != CharAnimState.Sit)
                modelRoot.localPosition = modelRootOrig;

            switch (state)
            {
                case CharAnimState.Idle:      AnimateIdle();      break;
                case CharAnimState.Walk:      AnimateWalk();      break;
                case CharAnimState.Repair:    AnimateRepair();    break;
                case CharAnimState.Carry:     AnimateCarry();     break;
                case CharAnimState.Celebrate: AnimateCelebrate(); break;
                case CharAnimState.Sit:       AnimateSit();       break;
            }
        }

        // ═══════════════════════════════════════════════════════════════
        // IDLE — cycles through 4 sub-animations:
        //   Phase 0: breathing + gentle sway
        //   Phase 1: looking around (head turns)
        //   Phase 2: crossing arms
        //   Phase 3: shifting weight (body leans side-to-side)
        // ═══════════════════════════════════════════════════════════════
        private void AnimateIdle()
        {
            idleCycleTimer += Time.deltaTime;
            float phase = (idleCycleTimer % IdleCycleDuration) / IdleCycleDuration; // 0..1
            float t = timer * 1.5f;

            // Reset body rotation each frame (fixes state leak)
            SetBodyRot(Vector3.zero);
            // Reset pelvis
            if (pelvis) pelvis.localRotation = pelvisRotOrig;
            // Reset legs to neutral — prevents crossed legs leaking from Walk/Repair
            ResetLegsToNeutral();

            if (phase < 0.30f)
            {
                // ── Phase 0: Breathing ─────────────────────────────────
                float bounce = Mathf.Sin(t) * 0.02f;
                SetBodyY(bounce);
                if (head)
                    head.localRotation = headRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t * 0.5f) * 2f);
                SetArmsRelaxed(t);
            }
            else if (phase < 0.55f)
            {
                // ── Phase 1: Looking around ────────────────────────────
                SetBodyY(Mathf.Sin(t) * 0.01f);
                float lookAngle = Mathf.Sin((phase - 0.30f) / 0.25f * Mathf.PI) * 25f; // smooth head turn
                if (head)
                    head.localRotation = headRotOrig * Quaternion.Euler(0, lookAngle, 0);
                SetArmsRelaxed(t);
            }
            else if (phase < 0.80f)
            {
                // ── Phase 2: Crossing arms ─────────────────────────────
                SetBodyY(Mathf.Sin(t) * 0.015f);
                if (head)
                    head.localRotation = headRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t * 0.5f) * 2f);
                // Arms folded across chest — blend in (first 10%) then blend out (last 5%)
                float crossBlend;
                float localP = (phase - 0.55f) / 0.25f; // 0..1 across the whole sub-phase
                if (localP < 0.10f)
                    crossBlend = Mathf.SmoothStep(0f, 1f, localP / 0.10f);
                else if (localP > 0.85f)
                    crossBlend = Mathf.SmoothStep(1f, 0f, (localP - 0.85f) / 0.15f);
                else
                    crossBlend = 1f;

                if (lArm)
                    lArm.localRotation = lArmRotOrig * Quaternion.Euler(
                        Mathf.Lerp(0f, -30f, crossBlend), 0,
                        Mathf.Lerp(0f, 50f, crossBlend));
                if (rArm)
                    rArm.localRotation = rArmRotOrig * Quaternion.Euler(
                        Mathf.Lerp(0f, -30f, crossBlend), 0,
                        Mathf.Lerp(0f, -50f, crossBlend));
                if (lForearm)
                    lForearm.localRotation = lForearmRotOrig * Quaternion.Euler(
                        Mathf.Lerp(0f, -70f, crossBlend), 0, 0);
                if (rForearm)
                    rForearm.localRotation = rForearmRotOrig * Quaternion.Euler(
                        Mathf.Lerp(0f, -70f, crossBlend), 0, 0);
            }
            else
            {
                // ── Phase 3: Shifting weight ───────────────────────────
                float shift = Mathf.Sin((phase - 0.80f) / 0.20f * Mathf.PI * 2f);
                SetBodyY(Mathf.Abs(shift) * 0.015f);
                SetBodyRot(new Vector3(0, 0, shift * 4f));
                if (head)
                    head.localRotation = headRotOrig * Quaternion.Euler(0, 0, -shift * 3f);
                SetArmsRelaxed(t);
            }
        }

        /// <summary>Default relaxed arm pose used by several idle sub-phases.</summary>
        private void SetArmsRelaxed(float t)
        {
            if (lArm) lArm.localRotation = lArmRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t * 0.7f) * 3f);
            if (rArm) rArm.localRotation = rArmRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t * 0.7f + 1f) * 3f);
            if (lForearm) lForearm.localRotation = lForearmRotOrig * Quaternion.Euler(Mathf.Sin(t * 0.6f) * 2f, 0, 0);
            if (rForearm) rForearm.localRotation = rForearmRotOrig * Quaternion.Euler(Mathf.Sin(t * 0.6f + 1f) * 2f, 0, 0);
        }

        // ═══════════════════════════════════════════════════════════════
        // WALK — big strides, arms alternating, pelvis rotates
        // ═══════════════════════════════════════════════════════════════
        private void AnimateWalk()
        {
            float t = timer * 5f;
            float bounce = Mathf.Abs(Mathf.Sin(t * 2f)) * 0.04f;
            SetBodyY(bounce);

            // Body leans slightly forward and sways side to side
            SetBodyRot(new Vector3(5f, 0, Mathf.Sin(t) * 3f));

            // Pelvis slight rotation to follow leg stride
            if (pelvis)
                pelvis.localRotation = pelvisRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t) * 4f);

            // Shoulders swing opposite to each other
            if (lArm)
                lArm.localRotation = lArmRotOrig * Quaternion.Euler(Mathf.Sin(t + Mathf.PI) * 22f, 0, Mathf.Sin(t + Mathf.PI) * 18f);
            if (rArm)
                rArm.localRotation = rArmRotOrig * Quaternion.Euler(Mathf.Sin(t) * 22f, 0, Mathf.Sin(t) * 18f);

            // Elbows bend on the backswing
            if (lForearm)
                lForearm.localRotation = lForearmRotOrig * Quaternion.Euler(Mathf.Max(0, Mathf.Sin(t + Mathf.PI)) * 25f, 0, 0);
            if (rForearm)
                rForearm.localRotation = rForearmRotOrig * Quaternion.Euler(Mathf.Max(0, Mathf.Sin(t)) * 25f, 0, 0);

            // Hips swing forward/back (big strides)
            if (lLeg) lLeg.localRotation = lLegRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t) * 35f);
            if (rLeg) rLeg.localRotation = rLegRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t + Mathf.PI) * 35f);

            // Knees bend on the recovery phase
            if (lCalf)
                lCalf.localRotation = lCalfRotOrig * Quaternion.Euler(Mathf.Max(0, -Mathf.Sin(t)) * 32f, 0, 0);
            if (rCalf)
                rCalf.localRotation = rCalfRotOrig * Quaternion.Euler(Mathf.Max(0, -Mathf.Sin(t + Mathf.PI)) * 32f, 0, 0);

            // Head stays stable
            if (head)
                head.localRotation = headRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t * 0.5f) * 1.5f);
        }

        // ═══════════════════════════════════════════════════════════════
        // REPAIR — leaning forward, forearms moving rapidly
        // ═══════════════════════════════════════════════════════════════
        private void AnimateRepair()
        {
            float t = timer * 4f;
            float lean = Mathf.Sin(t) * 5f;
            SetBodyRot(new Vector3(lean, 0, 0));

            // Reset pelvis and legs to neutral
            if (pelvis) pelvis.localRotation = pelvisRotOrig * Quaternion.Euler(lean * 0.5f, 0, 0);
            ResetLegsToNeutral();

            // Shoulders forward, little lateral movement
            if (lArm)
                lArm.localRotation = lArmRotOrig * Quaternion.Euler(-50f + Mathf.Sin(t) * 8f, 0, 25f);
            if (rArm)
                rArm.localRotation = rArmRotOrig * Quaternion.Euler(-50f + Mathf.Sin(t + Mathf.PI) * 8f, 0, -25f);

            // Forearms: rapid tool-work motion, elbows stay bent (~-70°)
            if (lForearm)
                lForearm.localRotation = lForearmRotOrig * Quaternion.Euler(-70f + Mathf.Sin(t * 2f) * 18f, 0, 0);
            if (rForearm)
                rForearm.localRotation = rForearmRotOrig * Quaternion.Euler(-70f + Mathf.Sin(t * 2f + Mathf.PI) * 18f, 0, 0);

            // Head looking slightly down at the work
            if (head)
                head.localRotation = headRotOrig * Quaternion.Euler(10f, 0, Mathf.Sin(t * 0.5f) * 3f);

            SetBodyY(Mathf.Sin(t * 2f) * 0.015f);
        }

        // ═══════════════════════════════════════════════════════════════
        // CARRY — arms forward holding something
        // ═══════════════════════════════════════════════════════════════
        private void AnimateCarry()
        {
            float t = timer * 2.5f;
            SetBodyY(Mathf.Sin(t) * 0.02f);
            SetBodyRot(new Vector3(-3f, 0, 0));
            if (pelvis) pelvis.localRotation = pelvisRotOrig;

            if (lArm)
                lArm.localRotation = lArmRotOrig * Quaternion.Euler(-55f, 0, 30f);
            if (rArm)
                rArm.localRotation = rArmRotOrig * Quaternion.Euler(-55f, 0, -30f);
            if (lForearm)
                lForearm.localRotation = lForearmRotOrig * Quaternion.Euler(-60f, 0, 0);
            if (rForearm)
                rForearm.localRotation = rForearmRotOrig * Quaternion.Euler(-60f, 0, 0);

            if (head)
                head.localRotation = headRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t * 0.5f) * 2f);

            float step = Mathf.Sin(t * 3f);
            if (lLeg) lLeg.localRotation = lLegRotOrig * Quaternion.Euler(0, 0, step * 6f);
            if (rLeg) rLeg.localRotation = rLegRotOrig * Quaternion.Euler(0, 0, -step * 6f);
        }

        // ═══════════════════════════════════════════════════════════════
        // CELEBRATE — jumping, arms up, head bobbing
        // ═══════════════════════════════════════════════════════════════
        private void AnimateCelebrate()
        {
            float t = timer * 3.5f;
            float jump = Mathf.Abs(Mathf.Sin(t));
            SetBodyY(jump * 0.10f);

            if (pelvis) pelvis.localRotation = pelvisRotOrig;

            if (lArm)
                lArm.localRotation = lArmRotOrig * Quaternion.Euler(-140f + Mathf.Sin(t) * 20f, 0, 40f);
            if (rArm)
                rArm.localRotation = rArmRotOrig * Quaternion.Euler(-140f + Mathf.Sin(t) * 20f, 0, -40f);
            if (lForearm)
                lForearm.localRotation = lForearmRotOrig * Quaternion.Euler(Mathf.Sin(t * 2f) * 30f - 20f, 0, 0);
            if (rForearm)
                rForearm.localRotation = rForearmRotOrig * Quaternion.Euler(Mathf.Sin(t * 2f + Mathf.PI) * 30f - 20f, 0, 0);

            if (head)
                head.localRotation = headRotOrig * Quaternion.Euler(0, Mathf.Sin(t * 2f) * 15f, 0);

            SetBodyRot(new Vector3(0, 0, Mathf.Sin(t * 2f) * 4f));

            if (lLeg) lLeg.localRotation = lLegRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t) * 10f);
            if (rLeg) rLeg.localRotation = rLegRotOrig * Quaternion.Euler(0, 0, -Mathf.Sin(t) * 10f);
            if (lCalf) lCalf.localRotation = lCalfRotOrig * Quaternion.Euler(Mathf.Sin(t) * 8f, 0, 0);
            if (rCalf) rCalf.localRotation = rCalfRotOrig * Quaternion.Euler(-Mathf.Sin(t) * 8f, 0, 0);
        }

        // ═══════════════════════════════════════════════════════════════
        // SIT — legs horizontal, body lowered, arms on lap
        // ═══════════════════════════════════════════════════════════════
        private void AnimateSit()
        {
            float t = timer * 0.8f;

            // Lower the whole model so the hips rest on the seat surface
            if (modelRoot != null)
                modelRoot.localPosition = modelRootOrig + new Vector3(0, seatSurfaceHeight - hipHeightAboveRoot, 0);

            SetBodyY(0f);
            SetBodyRot(Vector3.zero);
            if (pelvis) pelvis.localRotation = pelvisRotOrig;

            // Thighs forward (horizontal): negative X rotation swings the limb toward +Z
            if (lLeg) lLeg.localRotation = lLegRotOrig * Quaternion.Euler(-85f, 0, 0);
            if (rLeg) rLeg.localRotation = rLegRotOrig * Quaternion.Euler(-85f, 0, 0);

            // Calves back down to vertical (cancels the thigh rotation, keeps a slight forward tilt)
            if (lCalf) lCalf.localRotation = lCalfRotOrig * Quaternion.Euler(80f, 0, 0);
            if (rCalf) rCalf.localRotation = rCalfRotOrig * Quaternion.Euler(80f, 0, 0);

            // Arms hanging forward, hands resting on the knees
            if (lArm)
                lArm.localRotation = lArmRotOrig * Quaternion.Euler(-30f, 0, 10f);
            if (rArm)
                rArm.localRotation = rArmRotOrig * Quaternion.Euler(-30f, 0, -10f);
            if (lForearm)
                lForearm.localRotation = lForearmRotOrig * Quaternion.Euler(-30f, 0, 0);
            if (rForearm)
                rForearm.localRotation = rForearmRotOrig * Quaternion.Euler(-30f, 0, 0);

            // Gentle idle head motion
            if (head)
                head.localRotation = headRotOrig * Quaternion.Euler(0, Mathf.Sin(t) * 6f, Mathf.Sin(t * 0.7f) * 2f);
        }

        // ── Helpers ────────────────────────────────────────────────────
        private void ResetLegsToNeutral()
        {
            if (lLeg) lLeg.localRotation = lLegRotOrig;
            if (rLeg) rLeg.localRotation = rLegRotOrig;
            if (lCalf) lCalf.localRotation = lCalfRotOrig;
            if (rCalf) rCalf.localRotation = rCalfRotOrig;
        }

        private void SetBodyY(float y)
        {
            if (body) body.localPosition = bodyOrig + new Vector3(0, y, 0);
        }

        private void SetBodyRot(Vector3 angles)
        {
            if (body) body.localRotation = Quaternion.Euler(angles);
        }

        public void ResetPose()
        {
            if (modelRoot != null) modelRoot.localPosition = modelRootOrig;
            if (head)   { head.localPosition = headOrig; head.localRotation = headRotOrig; }
            if (body)   body.localPosition = bodyOrig;
            if (pelvis) pelvis.localRotation = pelvisRotOrig;
            if (lArm)   lArm.localRotation   = lArmRotOrig;
            if (rArm)   rArm.localRotation   = rArmRotOrig;
            if (lLeg)   lLeg.localRotation   = lLegRotOrig;
            if (rLeg)   rLeg.localRotation   = rLegRotOrig;
            if (lForearm) lForearm.localRotation = lForearmRotOrig;
            if (rForearm) rForearm.localRotation = rForearmRotOrig;
            if (lCalf)    lCalf.localRotation    = lCalfRotOrig;
            if (rCalf)    rCalf.localRotation    = rCalfRotOrig;
        }
    }
}
