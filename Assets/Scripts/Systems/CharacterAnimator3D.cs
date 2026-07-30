using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public enum CharAnimState
    {
        Idle,
        Walk,
        Repair,
        Carry,
        Celebrate
    }

    public class CharacterAnimator3D : MonoBehaviour
    {
        [SerializeField] private CharAnimState state = CharAnimState.Idle;
        [SerializeField] private float speed = 1f;

        private Transform head, body, lArm, rArm, lLeg, rLeg;
        private Vector3 headOrig, bodyOrig, lArmOrig, rArmOrig, lLegOrig, rLegOrig;
        private Quaternion headRotOrig, lArmRotOrig, rArmRotOrig;
        private float timer;

        public CharAnimState State
        {
            get => state;
            set => state = value;
        }

        public float Speed
        {
            get => speed;
            set => speed = value;
        }

        private void Awake()
        {
            FindParts();
            StoreOrigins();
        }

        private void FindParts()
        {
            foreach (Transform child in transform)
            {
                if (child.name == "ArmL") lArm = child;
                else if (child.name == "ArmR") rArm = child;
                else if (child.name == "LegL") lLeg = child;
                else if (child.name == "LegR") rLeg = child;
            }

            foreach (Transform child in transform)
            {
                if (child.name == "ChibiChar")
                {
                    foreach (Transform grandchild in child)
                    {
                        if (grandchild.name == "Body") body = grandchild;
                        else if (grandchild.name == "Head") head = grandchild;
                        else if (grandchild.name == "ArmL") lArm = grandchild;
                        else if (grandchild.name == "ArmR") rArm = grandchild;
                        else if (grandchild.name == "LegL") lLeg = grandchild;
                        else if (grandchild.name == "LegR") rLeg = grandchild;
                    }
                    break;
                }
            }
        }

        private void StoreOrigins()
        {
            if (head) { headOrig = head.localPosition; headRotOrig = head.localRotation; }
            if (body) bodyOrig = body.localPosition;
            if (lArm) { lArmOrig = lArm.localPosition; lArmRotOrig = lArm.localRotation; }
            if (rArm) { rArmOrig = rArm.localPosition; rArmRotOrig = rArm.localRotation; }
            if (lLeg) lLegOrig = lLeg.localPosition;
            if (rLeg) rLegOrig = rLeg.localPosition;
        }

        private void Update()
        {
            timer += Time.deltaTime * speed;

            switch (state)
            {
                case CharAnimState.Idle: AnimateIdle(); break;
                case CharAnimState.Walk: AnimateWalk(); break;
                case CharAnimState.Repair: AnimateRepair(); break;
                case CharAnimState.Carry: AnimateCarry(); break;
                case CharAnimState.Celebrate: AnimateCelebrate(); break;
            }
        }

        private void AnimateIdle()
        {
            float t = timer * 1.5f;
            float bounce = Mathf.Sin(t) * 0.02f;
            SetBodyY(bounce);

            if (head)
                head.localRotation = headRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t * 0.5f) * 2f);
        }

        private void AnimateWalk()
        {
            float t = timer * 4f;
            float bounce = Mathf.Sin(t * 2f) * 0.03f;
            SetBodyY(bounce);

            if (lLeg) lLeg.localPosition = lLegOrig + new Vector3(0, 0, Mathf.Sin(t) * 0.08f);
            if (rLeg) rLeg.localPosition = rLegOrig + new Vector3(0, 0, Mathf.Sin(t + Mathf.PI) * 0.08f);
            if (lArm) lArm.localRotation = lArmRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t + Mathf.PI) * 15f);
            if (rArm) rArm.localRotation = rArmRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t) * 15f);
            if (head) head.localRotation = headRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t * 0.5f) * 1.5f);
        }

        private void AnimateRepair()
        {
            float t = timer * 3f;
            float lean = Mathf.Sin(t) * 4f;
            SetBodyRot(lean);

            if (lArm)
            {
                lArm.localRotation = lArmRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t) * 20f - 30f);
                lArm.localPosition = lArmOrig + new Vector3(0, 0, Mathf.Sin(t + 1f) * 0.03f);
            }
            if (rArm)
            {
                rArm.localRotation = rArmRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t + Mathf.PI) * 15f - 20f);
                rArm.localPosition = rArmOrig + new Vector3(0, 0, Mathf.Sin(t) * 0.03f);
            }
            if (head) head.localRotation = headRotOrig * Quaternion.Euler(5, 0, Mathf.Sin(t * 0.5f) * 3f);
            SetBodyY(Mathf.Sin(t * 2f) * 0.02f);
        }

        private void AnimateCarry()
        {
            float t = timer * 2f;
            SetBodyY(Mathf.Sin(t) * 0.02f);

            if (lArm) lArm.localRotation = lArmRotOrig * Quaternion.Euler(0, 0, -40);
            if (rArm) rArm.localRotation = rArmRotOrig * Quaternion.Euler(0, 0, -40);
            if (lArm) lArm.localPosition = lArmOrig + new Vector3(-0.03f, 0, 0.05f);
            if (rArm) rArm.localPosition = rArmOrig + new Vector3(0.03f, 0, 0.05f);
            if (head) head.localRotation = headRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t * 0.5f) * 2f);

            float step = Mathf.Sin(t * 4f);
            if (lLeg) lLeg.localPosition = lLegOrig + new Vector3(0, 0, step * 0.05f);
            if (rLeg) rLeg.localPosition = rLegOrig + new Vector3(0, 0, -step * 0.05f);
        }

        private void AnimateCelebrate()
        {
            float t = timer * 3f;
            float jump = Mathf.Abs(Mathf.Sin(t));
            SetBodyY(jump * 0.08f);

            if (lArm) lArm.localRotation = lArmRotOrig * Quaternion.Euler(0, 0, Mathf.Sin(t) * 60f - 90f);
            if (rArm) rArm.localRotation = rArmRotOrig * Quaternion.Euler(0, 0, -Mathf.Sin(t) * 60f + 90f);
            if (head) head.localRotation = headRotOrig * Quaternion.Euler(0, Mathf.Sin(t * 2f) * 10f, 0);

            SetBodyRot(Mathf.Sin(t * 2f) * 2f);

            if (lLeg) lLeg.localPosition = lLegOrig + new Vector3(0, 0, Mathf.Sin(t) * 0.04f);
            if (rLeg) rLeg.localPosition = rLegOrig + new Vector3(0, 0, -Mathf.Sin(t) * 0.04f);
        }

        private void SetBodyY(float y)
        {
            if (body) body.localPosition = bodyOrig + new Vector3(0, y, 0);
        }

        private void SetBodyRot(float angle)
        {
            if (body) body.localRotation = Quaternion.Euler(0, 0, angle);
        }

        public void ResetPose()
        {
            if (head) { head.localPosition = headOrig; head.localRotation = headRotOrig; }
            if (body) body.localPosition = bodyOrig;
            if (lArm) { lArm.localPosition = lArmOrig; lArm.localRotation = lArmRotOrig; }
            if (rArm) { rArm.localPosition = rArmOrig; rArm.localRotation = rArmRotOrig; }
            if (lLeg) lLeg.localPosition = lLegOrig;
            if (rLeg) rLeg.localPosition = rLegOrig;
        }
    }
}
