using System;
using System.Collections.Generic;
using UnityEngine;

namespace ElectronicsRepairTycoon.Systems.Exterior
{
    public sealed class ExteriorTrafficVehicle : MonoBehaviour
    {
        public event Action OnWrap;

        private static readonly List<ExteriorTrafficVehicle> ActiveVehicles = new List<ExteriorTrafficVehicle>();
        private const float DefaultVehicleLength = 1.8f;
        private const float SafetyGap = 0.9f;

        private float speed;
        private float minX;
        private float maxX;
        private float laneZ;
        private int direction;
        private float vehicleLength = DefaultVehicleLength;
        private readonly List<Transform> wheelPivots = new List<Transform>();
        private readonly List<float> wheelRadii = new List<float>();
        private bool wheelCacheAttempted = false;

        public void Configure(float configuredSpeed, int configuredDirection, float configuredMinX, float configuredMaxX, float configuredLaneZ, float configuredVehicleLength = DefaultVehicleLength)
        {
            speed = Mathf.Max(0f, configuredSpeed);
            direction = configuredDirection < 0 ? -1 : 1;
            minX = configuredMinX;
            vehicleLength = Mathf.Max(DefaultVehicleLength, configuredVehicleLength);
            laneZ = configuredLaneZ;
            RecalculateMaxX();
            CacheWheelPivotsOnce();
        }

        public void SetVehicleLength(float configuredVehicleLength)
        {
            vehicleLength = Mathf.Max(DefaultVehicleLength, configuredVehicleLength);
            RecalculateMaxX();
        }

        public void RefreshWheelCache()
        {
            wheelCacheAttempted = false;
            CacheWheelPivotsOnce();
        }

        private void RecalculateMaxX()
        {
            maxX = Mathf.Max(minX + vehicleLength + SafetyGap, minX + vehicleLength + SafetyGap);
        }

        private void OnEnable()
        {
            if (!ActiveVehicles.Contains(this))
                ActiveVehicles.Add(this);
            CacheWheelPivotsOnce();
        }

        private void OnDisable()
        {
            ActiveVehicles.Remove(this);
        }

        private void Update()
        {
            float movement = speed * Time.deltaTime;
            if (movement <= 0f || !HasClearanceAhead()) return;

            CacheWheelPivotsOnce();

            var position = transform.localPosition;
            position.x += movement * direction;
            if (direction > 0 && position.x > maxX)
            {
                if (!CanEnterAt(minX)) return;
                position.x = minX;
                OnWrap?.Invoke();
            }
            else if (direction < 0 && position.x < minX)
            {
                if (!CanEnterAt(maxX)) return;
                position.x = maxX;
                OnWrap?.Invoke();
            }
            position.z = laneZ;
            transform.localPosition = position;
            RotateWheels(movement);
        }

        private void CacheWheelPivotsOnce()
        {
            if (wheelCacheAttempted) return;
            wheelCacheAttempted = true;

            wheelPivots.Clear();
            wheelRadii.Clear();
            var pivots = GetComponentsInChildren<Transform>(true);
            foreach (var pivot in pivots)
            {
                if (pivot.name != "WheelPivot") continue;

                wheelPivots.Add(pivot);
                var wheelCore = pivot.Find("WheelCore");
                float radius = wheelCore != null ? Mathf.Abs(wheelCore.localScale.x) * 0.5f : 0.12f;
                wheelRadii.Add(Mathf.Max(0.04f, radius));
            }
        }

        private void RotateWheels(float distance)
        {
            if (wheelPivots.Count == 0) return;

            // wheelRotationSign should match direction so wheels turn correctly on reverse lanes
            float sign = direction > 0 ? -1f : 1f;

            for (int i = 0; i < wheelPivots.Count; i++)
            {
                var pivot = wheelPivots[i];
                if (pivot == null) continue;

                float radius = i < wheelRadii.Count ? wheelRadii[i] : 0.12f;
                float angle = distance / Mathf.Max(0.04f, radius) * Mathf.Rad2Deg;
                pivot.Rotate(0f, 0f, angle * sign, Space.Self);
            }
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
