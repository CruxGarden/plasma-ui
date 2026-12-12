import QtQuick
import QtTest
import Crux.Plasma 1.0

TestCase {
    id: tc
    name: "Controls"
    width: 640
    height: 480
    visible: true
    when: windowShown
    property bool checked: false
    PlasmaProvider {
        id: field
        anchors.fill: parent
        paused: true
        reducedMotion: true
        PlasmaTabs {
            id: tabs
            PlasmaTabList {
                PlasmaTab {
                    value: "skip"
                    text: "Skip"
                    enabled: false
                }
                PlasmaTab {
                    id: first
                    value: "a b"
                    text: "One"
                }
                PlasmaTab {
                    id: second
                    value: "a-b"
                    text: "Two"
                }
            }
            PlasmaTabPanel {
                id: one
                value: "a b"
                sourceComponent: Text {
                    text: "1"
                }
            }
            PlasmaTabPanel {
                id: two
                value: "a-b"
                sourceComponent: Text {
                    text: "2"
                }
            }
        }
        PlasmaSwitch {
            id: toggle
            y: 80
            text: "Controlled"
            controlledChecked: tc.checked
            onRequested: next => tc.checked = next
        }
        PlasmaSwitch {
            id: fixed
            y: 120
            text: "Fixed"
            controlledChecked: false
        }
        PlasmaButton {
            id: button
            x: 300
            y: 80
            size: "sm"
            solid: true
            text: "Button"
        }
        PlasmaSlider {
            id: slide
            y: 175
            stepSize: 10
            value: 33
            Accessible.name: "Stepped"
        }
        PlasmaAccordion {
            id: outer
            y: 210
            width: 300
            defaultValue: ["a"]
            PlasmaAccordionItem {
                id: head
                title: "Outer"
                value: "a"
                width: 300
                bodyComponent: PlasmaAccordion {
                    PlasmaAccordionItem {
                        title: "Inner"
                        value: "first"
                        width: 250
                    }
                    PlasmaAccordionItem {
                        title: "Other inner"
                        value: "last"
                        width: 250
                    }
                }
            }
            PlasmaAccordionItem {
                id: last
                title: "Last"
                value: "b"
                width: 300
                bodyComponent: TextInput {
                    text: "Focus"
                }
            }
        }
    }
    function test_tabs() {
        compare(tabs.value, "a b");
        verify(one.active && !two.active);
        first.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Right);
        compare(tabs.value, "a-b");
        verify(second.activeFocus);
        verify(!one.active && two.active);
        keyClick(Qt.Key_Right);
        verify(first.activeFocus);
        tabs.controlledValue = "a-b";
        tabs.select("a b");
        compare(tabs.value, "a-b");
        tabs.controlledValue = undefined;
        tabs.orientation = "vertical";
        first.forceActiveFocus();
        keyClick(Qt.Key_Up);
        verify(second.activeFocus);
        keyClick(Qt.Key_Home);
        verify(first.activeFocus);
    }
    function test_accordion() {
        verify(head.expanded);
        head.focusHeader();
        keyClick(Qt.Key_Down);
        verify(last.trigger.activeFocus);
        let inner = head.bodyItem.children[0].item;
        inner.children[1].focusHeader();
        keyClick(Qt.Key_Down);
        verify(inner.children[0].trigger.activeFocus);
        last.focusHeader();
        keyClick(Qt.Key_Space);
        verify(!head.expanded && last.expanded);
        keyClick(Qt.Key_Space);
        verify(!last.bodyItem.enabled);
        outer.type = "multiple";
        outer.toggle("a");
        outer.toggle("b");
        verify(head.expanded && last.expanded);
        outer.controlledValue = ["b"];
        outer.toggle("a");
        verify(!head.expanded && last.expanded);
    }
    function test_slider() {
        compare(slide.value, 30);
        compare(slide.position, .3);
        slide.forceActiveFocus();
        keyClick(Qt.Key_Right);
        compare(slide.value, 40);
        slide.controlledValue = 25;
        keyClick(Qt.Key_Right);
        compare(slide.value, 30);
        slide.controlledValue = 200;
        compare(slide.value, 100);
        slide.to = 0;
        compare(slide.value, 0);
    }
    function test_switch() {
        compare(toggle.indicator.width, 46);
        mouseClick(toggle, toggle.width - 5, 10);
        verify(toggle.checked && tc.checked);
        toggle.forceActiveFocus();
        keyClick(Qt.Key_Space);
        verify(!toggle.checked && !tc.checked);
        mouseClick(fixed);
        verify(!fixed.checked);
        toggle.enabled = false;
        mouseClick(toggle);
        verify(!toggle.checked);
    }
    function test_button() {
        compare(button.height, 32);
        compare(button.contentItem.color, field.style.darkInk);
        compare(button.panel.radius, 16);
        button.enabled = false;
        mouseClick(button);
        compare(field.energy, 0);
        verify(!field.supported);
    }

    function test_pressOrigin() {
        button.enabled = true;
        field.reducedMotion = false;
        let idx = field.pulseIndex;
        mouseClick(button, 12, 10);
        compare(field.pulses[idx][0], button.x + 12);
        compare(field.pulses[idx][1], button.y + 10);
        button.forceActiveFocus(Qt.TabFocusReason);
        idx = field.pulseIndex;
        keyClick(Qt.Key_Space);
        compare(field.pulses[idx][0], button.x + button.width / 2);
        compare(field.pulses[idx][1], button.y + button.height / 2);
        field.reducedMotion = true;
    }
    function test_accessibility() {
        compare(first.Accessible.role, Accessible.PageTab);
        compare(first.Accessible.selected, tabs.value === first.value);
        compare(head.trigger.Accessible.name, "Outer");
        compare(slide.Accessible.name, "Stepped");
        compare(one.Accessible.name, "One");
    }
}
