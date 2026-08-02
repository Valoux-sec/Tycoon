using System.Collections.Generic;
using UnityEngine;

namespace ElectronicsRepairTycoon.Systems.Exterior
{
    public sealed class ExteriorTrafficVehicle : MonoBehaviour
    {
        private static readonly List<ExteriorTrafficVehicle> ActiveVehicles = new List<ExteriorTrafficVehicle>();
        private const float DefaultVehicleLength = 1.8f;
        private const float SafetyGap = 0.9f;

        private float speed;
        private float minX;
        private float maxX;
        private float laneZ;
        private int direction;
        private float vehicleLength = DefaultVehicleLength;

        public void Configure(float configuredSpeed, int configuredDirection, float configuredMinX, float configuredMaxX, float configuredLaneZ, float configuredVehicleLength = DefaultVehicleLength)
        {
            speed = Mathf.Max(0f, configuredSpeed);
            direction = configuredDirection < 0 ? -1 : 1;
            minX = configuredMinX;
            vehicleLength = Mathf.Max(DefaultVehicleLength, configuredVehicleLength);
            maxX = Mathf.Max(configuredMinX + vehicleLength + SafetyGap, configuredMaxX);
            laneZ = configuredLaneZ;
        }

        private void OnEnable()
        {
            if (!ActiveVehicles.Contains(this))
                ActiveVehicles.Add(this);
        }

        private void OnDisable()
        {
            ActiveVehicles.Remove(this);
        }

        private void Update()
        {
            float movement = speed * Time.deltaTime;
            if (movement <= 0f || !HasClearanceAhead()) return;

            var position = transform.localPosition;
            position.x += movement * direction;
            if (direction > 0 && position.x > maxX)
            {
                if (!CanEnterAt(minX)) return;
                position.x = minX;
            }
            else if (direction < 0 && position.x < minX)
            {
                if (!CanEnterAt(maxX)) return;
                position.x = maxX;
            }
            position.z = laneZ;
            transform.localPosition = position;
        }

        private bool HasClearanceAhead()
        {
            float loopLength = maxX - minX;
            if (loopLength <= 0f) return true;

            foreach (var other in ActiveVehicles)
            {
                if (other == null || other == this) continue;
                if (other.direction != direction || Mathf.Abs(other.laneZ - laneZ) > 0.01f) continue;

                float distanceAhead = direction > 0
                    ? ForwardDistance(transform.localPosition.x, other.transform.localPosition.x, loopLength)
                    : ForwardDistance(other.transform.localPosition.x, transform.localPosition.x, loopLength);

                float requiredGap = (vehicleLength + other.vehicleLength) * 0.5f + SafetyGap;
                if (distanceAhead > 0.001f && distanceAhead < requiredGap)
                    return false;
            }

            return true;
        }

        private bool CanEnterAt(float entryX)
        {
            foreach (var other in ActiveVehicles)
            {
                if (other == null || other == this) continue;
                if (other.direction != direction || Mathf.Abs(other.laneZ - laneZ) > 0.01f) continue;
                float requiredGap = (vehicleLength + other.vehicleLength) * 0.5f + SafetyGap;
                if (Mathf.Abs(other.transform.localPosition.x - entryX) < requiredGap)
                    return false;
            }
            return true;
        }

        private float ForwardDistance(float from, float to, float loopLength)
        {
            float distance = to - from;
            if (distance < 0f)
                distance += loopLength;
            return distance;
        }

    }
}
