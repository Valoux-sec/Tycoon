using UnityEngine;

namespace ElectronicsRepairTycoon.Systems.Exterior
{
    public sealed class ExteriorTrafficVehicle : MonoBehaviour
    {
        private float speed;
        private float minX;
        private float maxX;
        private int direction;

        public void Configure(float configuredSpeed, int configuredDirection, float configuredMinX, float configuredMaxX)
        {
            speed = Mathf.Max(0f, configuredSpeed);
            direction = configuredDirection < 0 ? -1 : 1;
            minX = configuredMinX;
            maxX = configuredMaxX;
        }

        private void Update()
        {
            transform.position += Vector3.right * (speed * direction * Time.deltaTime);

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
