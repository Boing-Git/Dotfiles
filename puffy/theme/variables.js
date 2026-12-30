.pragma library

var reduceMotion = false;
var blurAmount = 22;
var clockDateBadgeColor = "secondary";
var clockDateShape = "12SidedCookie";
var clockHandThickness = 16;
var clockSecondHandStyle = "Orbiting Dot";
var clockShape = "12SidedCookie";
var clockShowCenterDot = false;
var clockShowDate = true;
var clockShowTicks = false;
var componentColors = "scheme";
var componentOpacity = 0.55;
var controlCenterGrid = "4x4";
var cornerPower = 3;
var desktopCalenderAnchorCurve = 0;
var desktopCalenderAnchorEnabled = false;
var desktopCalenderAnchorPoint = "Center";
var desktopCalenderEnabled = false;
var desktopClockAnchorCurve = 2;
var desktopClockAnchorEnabled = false;
var desktopClockAnchorPoint = "Center";
var desktopClockEnabled = true;
var desktopIconsEnabled = true;
var desktopIconsPlacement = "Free";
var desktopIconsSpacing = 0;
var desktopFolderStyle = "Cookie";
var desktopFolderOpening = "Spin";
var desktopMediaPlayerAnchorCurve = 4;
var desktopMediaPlayerAnchorEnabled = false;
var desktopMediaPlayerAnchorExpandFix = false;
var desktopSystemVitalsEnabled = true;
var desktopSystemVitalsAnchorEnabled = false;
var desktopSystemVitalsAnchorPoint = "Center";
var desktopSystemVitalsAnchorCurve = 2;
var desktopSystemVitalsBackgroundEnabled = true;
var desktopWeatherEnabled = false;
var desktopWeatherPlace = "Kharar";
var desktopWeatherUnit = "Fahrenheit";
var desktopTodoEnabled = true;
var desktopWaterEnabled = false;
var desktopWaterGoal = 8;
var desktopBatteryEnabled = false;
var desktopSystemVitalsShowDisk = true;
var desktopAudioVisualizerEnabled = true;
var desktopAudioVisualizerAnchorEnabled = false;
var desktopAudioVisualizerAnchorPoint = "Center";
var desktopAudioVisualizerAnchorCurve = 1;
var desktopAudioVisualizerBars = 20;
var desktopAudioVisualizerBackgroundEnabled = true;
var desktopAudioVisualizerShape = "Flower";
var desktopAudioVisualizerShapeMode = "All Shapes";
var desktopAudioVisualizerColorMode = "Gradient";
var desktopAudioVisualizerColor = "surface_variant";
var desktopAudioVisualizerGradientStart = "primary";
var desktopAudioVisualizerGradientEnd = "tertiary";
var desktopAudioVisualizerLayout = "Linear";
var desktopAudioVisualizerLineArrangement = "Shape";
var desktopAudioVisualizerLineThickness = 14.5;
var desktopAudioVisualizerLineMirror = true;
var desktopAudioVisualizerLineDirection = "Right to Left";
var desktopAudioVisualizerPositionShape = "Circle";
var desktopAudioVisualizerShapeSize = 28;
var desktopAudioVisualizerSpacing = 13;
var desktopAudioVisualizerRadius = 104;
var desktopAudioVisualizerPresets = "[]";
var desktopMediaPlayerAnchorPoint = "Center";
var desktopMediaPlayerEnabled = true;
var flickDeceleration = 1500;
var fontBaselineEnabled = true;
var fontGrading = -11;
var fontItalic = false;
var fontRounding = 100;
var fontWeight = 600;
var gameMode = false;
var m3EmphasizedAccelerate = [ 0.300000, 0.000000, 0.800000, 0.150000 ];
var m3EmphasizedDecelerate = [ 0.050000, 0.700000, 0.100000, 1.000000 ];
var m3ExpressiveSpatialFast = [ 0.420000, 1.670000, 0.210000, 0.900000 ];
var m3ExpressiveSpatialSlow = [ 0.390000, 1.290000, 0.350000, 0.980000 ];
var m3Standard = [ 0.200000, 0.000000, 0.000000, 1.000000 ];
var m3StandardAccelerate = [ 0.300000, 0.000000, 1.000000, 1.000000 ];
var m3StandardDecelerate = [ 0.000000, 0.000000, 0.000000, 1.000000 ];
var maximumFlickVelocity = 3000;
var mediaPlayerArtOffsetX = 0;
var mediaPlayerArtOffsetY = 51;
var mediaPlayerArtPops = false;
var mediaPlayerArtScale = 2;
var mediaPlayerExpandOverlaps = false;
var mediaPlayerLyricsAutoScroll = true;
var mediaPlayerLyricsExpansion = "Vertical";
var mediaPlayerOrientation = "Horizontal";
var mediaPlayerShape = "GhostIsh";
var mediaPlayerWaveThickness = 10;
var overviewGridColumns = 5;
var overviewGridRows = 2;
var overviewScale = 0.7;
var paddingLarge = 24;
var paddingMedium = 16;
var paddingSmall = 8;
var panelOpacity = 0.65;
var widgetOpacity = 0.65;
var panelStyle = "Attached";
var pillPosition = "Left";
var clockPillMode = "Dodge Windows";
var radiusAmount = 0.5;
var radiusSmall = 8;
var spacingLarge = 24;
var spacingMedium = 16;
var spacingSmall = 11;
var wallpaperMaskColor = "primary";
var wallpaperMaskEnabled = false;
var wallpaperMaskOffsetX = 0;
var wallpaperMaskOffsetY = 93;
var wallpaperMaskScale = 1;
var wallpaperMaskShape = "Clamshell";

          // "Flat" positions flush against the screen edge exactly the same as "Attached" does
          // (see defaultEdgeMargin in TopPills.qml, activeMargin in Overview.qml,
          // and the margin in ClockStrut.qml — all four already treat the two styles identically
          // for zero margin) but this file only zeroed the edge-touching corner for "Attached",
          // not "Flat" — so a "Flat" pill sat flush against the screen edge while still rendering
          // a full rounded corner there, which then got clipped by the actual screen boundary
          // instead of rendering flush, leaving a visible gap/notch where the curve was cut off.
          function _isFlush(style) { return style === "Attached" || style === "Flat"; }

          function getTopLeftRadius(style, pos, isGame, defRad) {
              var rad = (defRad !== undefined && defRad !== null) ? defRad : 24;
              if (isGame || !style || !pos) return rad;
              if (_isFlush(style) && (pos === "Top" || pos === "Left")) return 0;
              if (style === "Framed") return 0;
              return rad;
          }

          function getTopRightRadius(style, pos, isGame, defRad) {
              var rad = (defRad !== undefined && defRad !== null) ? defRad : 24;
              if (isGame || !style || !pos) return rad;
              if (_isFlush(style) && (pos === "Top" || pos === "Right")) return 0;
              if (style === "Framed") return 0;
              return rad;
          }

          function getBottomLeftRadius(style, pos, isGame, defRad) {
              var rad = (defRad !== undefined && defRad !== null) ? defRad : 24;
              if (isGame || !style || !pos) return rad;
              if (_isFlush(style) && (pos === "Bottom" || pos === "Left")) return 0;
              if (style === "Framed") return 0;
              return rad;
          }

          function getBottomRightRadius(style, pos, isGame, defRad) {
              var rad = (defRad !== undefined && defRad !== null) ? defRad : 24;
              if (isGame || !style || !pos) return rad;
              if (_isFlush(style) && (pos === "Bottom" || pos === "Right")) return 0;
              if (style === "Framed") return 0;
              return rad;
          }

          function fuzzyMatch(pattern, str) {
              if (!pattern) return true;
              if (!str) return false;
              pattern = pattern.toLowerCase();
              str = str.toLowerCase();
              var words = pattern.split(/\s+/);
              for (var w = 0; w < words.length; w++) {
                  var word = words[w];
                  if (!word) continue;
                  var patternIdx = 0;
                  var found = false;
                  for (var i = 0; i < str.length; i++) {
                      if (str[i] === word[patternIdx]) {
                          patternIdx++;
                          if (patternIdx === word.length) {
                              found = true;
                              break;
                          }
                      }
                  }
                  if (!found) return false;
              }
              return true;
          }

          function fuzzyMatchScore(pattern, str) {
              if (!pattern) return 1;
              if (!str) return 0;
              var lowerPattern = pattern.toLowerCase();
              var lowerStr = str.toLowerCase();
              if (lowerStr === lowerPattern) return 1000;
              if (lowerStr.startsWith(lowerPattern)) return 500;
              if (lowerStr.includes(lowerPattern)) return 300;
              var words = lowerPattern.split(/\s+/);
              var totalScore = 0;
              for (var w = 0; w < words.length; w++) {
                  var word = words[w];
                  if (!word) continue;
                  var patternIdx = 0;
                  var score = 0;
                  var consecutive = 0;
                  var found = false;
                  for (var i = 0; i < lowerStr.length; i++) {
                      if (lowerStr[i] === word[patternIdx]) {
                          score += 10 + (consecutive * 5);
                          if (i === 0) score += 50;
                          else if (lowerStr[i-1] === ' ' || lowerStr[i-1] === '-') score += 30;
                          else if (str[i] >= 'A' && str[i] <= 'Z') score += 20;
                          consecutive++;
                          patternIdx++;
                          if (patternIdx === word.length) {
                              if (i === lowerStr.length - 1 || lowerStr[i+1] === ' ') score += 20;
                              found = true;
                              totalScore += score;
                              break;
                          }
                      } else {
                          consecutive = 0;
                      }
                  }
                  if (!found) return 0;
              }
              return totalScore - lowerStr.length;
          }

          var notificationHistory = [];
          var historyUpdated = 0;
          // Set by theme/Vars.qml. An entry's own dismiss() removes it in here, so this is how
          // the shell hears about it.
          var historyChanged = null;

          function pushNotification(modelData) {
              if (!modelData) return;
              var uniqueId = modelData.seqId !== undefined ? modelData.seqId : (modelData.id !== undefined ? modelData.id : Math.random());
              for (var i = 0; i < notificationHistory.length; i++) {
                  if (notificationHistory[i].seqId === uniqueId) return;
              }
              var actionsArray = [];
              if (modelData.actions) {
                  for (var j = 0; j < modelData.actions.length; j++) {
                      actionsArray.push({ identifier: modelData.actions[j].identifier, text: modelData.actions[j].text });
                  }
              }
              var n = {
                  seqId: uniqueId,
                  appName: modelData.appName,
                  appIcon: modelData.appIcon,
                  summary: modelData.summary,
                  body: modelData.body,
                  image: modelData.image,
                  urgency: modelData.urgency,
                  actions: actionsArray,
                  expireTimeout: modelData.expireTimeout,
                  defaultTimeout: modelData.defaultTimeout,
                  invokeAction: function(id) { try { modelData.invokeAction(id); } catch(e) {} },
                  dismiss: function() { try { modelData.dismiss(); } catch(e) {} removeNotification(this.seqId); }
              };
              notificationHistory.unshift(n);
              historyUpdated++;
          }

          function removeNotification(seqId) {
              var initialLen = notificationHistory.length;
              notificationHistory = notificationHistory.filter(function(n) { return n.seqId !== seqId; });
              if (notificationHistory.length !== initialLen) {
                  historyUpdated++;
                  if (historyChanged) historyChanged();
              }
          }

          function clearNotifications() {
              for (var i = 0; i < notificationHistory.length; i++) {
                  var n = notificationHistory[i];
                  if (n && typeof n.dismiss === 'function' && !n.closed) n.dismiss();
              }
              notificationHistory = [];
              historyUpdated++;
          }
