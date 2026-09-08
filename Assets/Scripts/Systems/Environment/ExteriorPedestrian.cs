using UnityEngine;

namespace ElectronicsRepairTycoon.Systems.Exterior
{
    public sealed class ExteriorPedestrian : MonoBehaviour
    {
        private float speed;
        private float minX;
        private float maxX;
        private int direction;
        private float phase;
        private float walkZ;
        private Vector3 baseScale;

        public void Configure(float configuredSpeed, int configuredDirection, float configuredMinX, float configuredMaxX, float configuredPhase)
        {
            speed = Mathf.Max(0f, configuredSpeed);
            direction = configuredDirection < 0 ? -1 : 1;
            minX = configuredMinX;
            maxX = configuredMaxX;
            phase = configuredPhase;
            walkZ = transform.localPosition.z;
            baseScale = transform.localScale;
        }

        private void Update()
        {
            var position = transform.localPosition;
            position.x += speed * direction * Time.deltaTime;
            position.z = walkZ;
            transform.localPosition = position;

            float step = Mathf.Sin(Time.time * 8f + phase) * 0.025f;
            transform.localScale = baseScale + new Vector3(0f, step, 0f);

            if (direction > 0 && transform.localPosition.x > maxX)
                WrapTo(minX);
            else if (direction < 0 && transform.localPosition.x < minX)
                WrapTo(maxX);
        }

        private void WrapTo(float x)
        {
            var position = transform.localPosition;
            position.x = x;
            transform.localPosition = position;
        }
    }
}
