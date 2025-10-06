# Session 9: Feedback Enhancement - Testing Guide

## 🎯 Features to Test

### 1. Quick Feedback Widget (Home Tab)

**Location**: Home Tab → Scrolls down to "Smart Actions" section

**Steps to trigger**:
1. Go to Home tab
2. Tap "Create Focus Block" card
3. Select any activity type (e.g., "Deep Work")
4. Choose a short duration (15 min)
5. Tap "Create Focus Block"
6. Wait a few seconds, then tap "Stop Block"
7. Return to Home tab
8. **Scroll down** - You should see "Rate Your Recent Blocks" card

**Expected behavior**:
- Card shows with title "Rate Your Recent Blocks"
- Shows up to 3 recent blocks
- Each block has:
  - Activity icon and name
  - Time and duration
  - 5 emoji rating buttons (1-5)
  - "Add context & details" link

**Quick rating test**:
1. Tap any emoji (e.g., tap the 😊 4/5 rating)
2. Button highlights
3. After 0.5 seconds, alert appears:
   - "✅ Thanks! Your feedback improved recommendations at 10:00 by +X%"
   - Or "✅ Thanks! Your feedback confirmed our prediction for 10:00"
4. Tap "Great!" to dismiss
5. Block disappears from widget (or widget disappears if no more blocks)

### 2. Detailed Feedback Option

**Steps**:
1. In Quick Feedback Widget
2. Tap "Add context & details" link
3. Full EnergyFeedbackSheet opens with:
   - Energy rating (1-5)
   - Performance rating (1-5)
   - Context tags (optional)

### 3. Feedback Contribution Statistics (Profile Tab)

**Location**: Profile Tab → After streak statistics

**Prerequisites**: Must have at least 1 feedback submission

**Steps**:
1. Complete step 1 above (submit at least one feedback)
2. Go to Profile tab
3. Scroll down past User Info and Streak Statistics
4. **Look for "Your Contribution" card**

**Expected display**:
```
┌─────────────────────────────────────┐
│ 📈 Your Contribution                │
│ Impact of your feedback on          │
│ predictions                         │
├─────────────────────────────────────┤
│ ✓ 1 Feedback Submissions            │
│ 🕐 1 Hours Tracked                  │
├─────────────────────────────────────┤
│ 🎯 85% Prediction Accuracy          │
│ 🧠 10% Model Confidence             │
├─────────────────────────────────────┤
│ ⭐ Most Accurate Hours              │
│ [10:00] [14:00] ...                 │
├─────────────────────────────────────┤
│ 💡 Submit 4 more feedback to see    │
│    personalized insights            │
└─────────────────────────────────────┘
```

**To see progression**:
1. Submit more feedback (5+ submissions)
2. Watch metrics change:
   - Total submissions increases
   - More hours tracked
   - Confidence level increases (up to 100%)
   - Different insights appear based on accuracy

### 4. Insight Messages (Profile Tab)

Based on your contribution level, you'll see different insights:

- **< 5 submissions**: "Submit X more feedback to see personalized insights"
- **≥ 5 submissions + ≥80% accuracy**: "Excellent! Your feedback is highly consistent with predictions"
- **≥ 5 submissions + 60-80% accuracy**: "Good progress! Keep providing feedback to improve accuracy"
- **< 30% confidence**: "More feedback needed for reliable predictions"
- **Other**: "Your energy patterns are unique - predictions are adapting"

---

## 🐛 Troubleshooting

### Widget not appearing?

**Check**:
1. Have you completed a focus block in the last hour?
2. Did you already rate it (check in focus block detail)?
3. Scroll down on Home tab - widget appears after Smart Actions section

### Statistics card not appearing?

**Check**:
1. Have you submitted at least 1 feedback?
2. Scroll down on Profile tab - card appears after streak statistics
3. Try submitting feedback via the widget or the existing feedback sheet

### Impact message not showing?

**Check**:
1. After tapping emoji rating, wait 0.3 seconds
2. Alert should pop up automatically
3. If blocked by sheets/navigation, dismiss them first

---

## 📊 Testing Scenarios

### Scenario 1: First-time user (No feedback yet)
- **Home**: No Quick Feedback Widget visible (expected)
- **Profile**: No Contribution Card visible (expected)
- **Action**: Create + complete a block → Rate it
- **Result**: Widget appears, statistics card appears after first rating

### Scenario 2: Active user (5+ feedbacks)
- **Home**: Quick Feedback Widget shows recent blocks
- **Profile**: Full statistics with all metrics
- **Action**: Rate a block with low energy (1-2)
- **Result**: Impact message shows adjustment, accuracy may change

### Scenario 3: Consistent user (10+ feedbacks, high accuracy)
- **Profile**: Shows "Excellent!" insight
- **Statistics**: 80%+ accuracy, 50%+ confidence
- **Most Accurate Hours**: Shows 5 hours with badges

---

## 🎯 Success Criteria

- ✅ Quick Feedback Widget appears after completing blocks
- ✅ Rating buttons work and provide haptic feedback
- ✅ Impact message displays after rating
- ✅ Statistics card appears after first feedback
- ✅ Metrics update in real-time
- ✅ Most accurate hours display correctly
- ✅ Insights change based on contribution level

---

## 📝 Notes

- Widget checks for blocks every time Home tab refreshes
- Statistics recalculate on each Profile tab view
- Feedback data persists across app sessions
- Impact calculation compares before/after energy profile scores
