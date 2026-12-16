import QtQuick
import "../../theme"

// Puffy's text: every shell's SmoothText (its rendering and the font on All shells) with Puffy's
// own weight, grade and rounding settings on top
SmoothText {
    property int setWeight: 400
    property int setGrade: 0
    property int setRound: 0

    color: "black"   // (a plain Text's own default: SmoothText needs one)
    antialiasing: true
    font.italic: Vars.fontItalic
    
    font.weight: Vars.fontBaselineEnabled ? Math.max(100, Math.min(1000, Vars.fontWeight + (setWeight - 400))) : setWeight
    
    font.variableAxes: Vars.fontBaselineEnabled ? {
        "ROND": Math.max(0, Math.min(100, Vars.fontRounding + setRound)),
        "GRAD": Math.max(-200, Math.min(150, Vars.fontGrading + setGrade))
    } : {
        "ROND": setRound,
        "GRAD": setGrade
    }
}
