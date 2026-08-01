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
        private Vector3 baseScale;

        public void Configure(float configuredSpeed, int configuredDirection, float configuredMinX, float configuredMaxX, float configuredPhase)
        {
            speed = Mathf.Max(0f, configuredSpeed);
            direction = configuredDirection < 0 ? -1 : 1;
            minX = configuredMinX;
            maxX = configuredMaxX;
            phase = configuredPhase;
            baseScale = transform.localScale;
        }

        private void Update()
        {
            transform.position += Vector3.right * (speed * direction * Time.deltaTime);

            float step = Mathf.Sin(Time.time * 8f + phase) * 0.025f;
            transform.localScale = baseScale + new Vector3(0f, step, 0f);

            if (direction > 0 && transform.position.x > maxX)
                WrapTo(minX);
            else if (direction < 0 && transform.position.x < minX)
                WrapTo(maxX);
        }

        private void WrapTo(float x)
        {
            var position = transform.position;
            position.x = x;
            transform.position = position;
        }
    }
}
