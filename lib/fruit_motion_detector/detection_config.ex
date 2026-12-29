defmodule FruitMotionDetector.DetectionConfig do
  defstruct fps: 15,

            # Image preprocessing
            threshold: 65,
            blur_size: 3,
            min_object_area: 50,
            max_object_area: 5000,

            # Conveyor boundary exclusion
            top_margin: 30,
            bottom_margin: 30,
            left_margin: 0,
            right_margin: 0,

            # Motion classification
            expected_speed: 6.0,
            expected_direction: 0.0,
            stationary_threshold: 0.5,
            speed_tolerance: 0.30,
            direction_tolerance: 20.0,

            # Object matching
            max_match_distance: 40.0,
            max_area_change: 0.60,

            # Automatic calibration
            auto_calibration: true,
            calibration_frames: 20,
            min_calibration_samples: 10,

            # Erratic movement detection
            motion_history: 5,
            direction_change_threshold: 30.0,
            speed_change_threshold: 0.50,
            min_erratic_changes: 2,
            enable_logging: true
end
