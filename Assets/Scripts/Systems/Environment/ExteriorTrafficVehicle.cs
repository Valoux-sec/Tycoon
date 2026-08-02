using System.Collections.Generic;
using UnityEngine;

namespace ElectronicsRepairTycoon.Systems.Exterior
{
    public sealed class ExteriorTrafficVehicle : MonoBehaviour
    {
        private static readonly List<ExteriorTrafficVehicle> ActiveVehicles = new List<ExteriorTrafficVehicle>();
        private const float VehicleLength = 1.8f;
        private const float SafetyGap = 0.9f;

        private float speed;
        private float minX;
        private float maxX;
        private float laneZ;
        private int direction;

        public void Configure(float configuredSpeed, int configuredDirection, float configuredMinX, float configuredMaxX, float configuredLaneZ)
        {
            speed = Mathf.Max(0f, configuredSpeed);
            direction = configuredDirection < 0 ? -1 : 1;
            minX = configuredMinX;
            maxX = Mathf.Max(configuredMinX + VehicleLength + SafetyGap, configuredMaxX);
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

                if (distanceAhead > 0.001f && distanceAhead < VehicleLength + SafetyGap)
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
                if (Mathf.Abs(other.transform.localPosition.x - entryX) < VehicleLength + SafetyGap)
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
