//! The split under the owner layout (LLP 1123 D2): its list is a pane in a
//! block of its column beside the detail's pane, and each pane's band takes
//! the window's unsafe sides only where the pane meets them.
use super::regression::act;
use super::*;
use exact_kernel::{BlockAxis, BlockShown};

/// `p` laid out under the owner layout from its next commit on.
fn owners(mut p: Presenter<()>) -> Presenter<()> {
    p.host.runner_mut().kernel_mut().set_owner_layout(true);
    assert_eq!(p.after_commit(), None);
    p
}

/// A route's block's size, where it has one.
fn block(p: &Presenter<()>, view: ViewId) -> Option<(BlockAxis, BlockAxis)> {
    p.host
        .kernel()
        .host_block(view)
        .map(|b| (b.width, b.height))
}

#[test]
fn under_the_owner_layout_the_list_is_a_pane_in_its_columns_block() {
    let mut p = owners(boot(1200., ""));
    let home = id(&p, "route-home");
    let column = Some((BlockAxis::Is(320.), BlockAxis::Is(800.)));
    assert_eq!(block(&p, home), column);
    assert_eq!(cover(&p, home), None, "no cover narrows it");
    assert_eq!(
        p.host.kernel().node(id(&p, "rows")).unwrap().frame.width,
        320.
    );
    assert_eq!(p.box_of(id(&p, "rows")).unwrap().rect.0, 0.);
    assert_eq!(p.host.kernel().host_block_shown(home), BlockShown::Beside);
    // Live beside the detail, not live under a presentation over both
    tap(&mut p, "a");
    assert!(!p.host.runner().inactive(id(&p, "a")));
    tap(&mut p, "sheet-item");
    assert_eq!(p.host.kernel().host_block_shown(home), BlockShown::Under);
    assert!(p.host.runner().inactive(id(&p, "a")));
    tap(&mut p, "close");
    assert_eq!(p.host.kernel().host_block_shown(home), BlockShown::Beside);
    // Without the split it is an ordinary route again, in a block of its parent's size
    assert_eq!(p.resize(800., 800.), None);
    assert!(state(&mut p).is_null());
    assert_eq!(
        block(&p, home),
        Some((BlockAxis::Is(800.), BlockAxis::Is(800.)))
    );
    assert_eq!(p.host.kernel().host_block_shown(home), BlockShown::InStack);
    assert_eq!(p.resize(1200., 800.), None);
    assert_eq!(block(&p, home), column);
}

#[test]
fn under_the_owner_layout_a_list_is_refused_only_where_its_margin_box_leaves_its_column() {
    // A list that fills its column splits; one its padding widens past it is refused, once
    for (attributes, splits) in [
        (r#"width="100%" height=800"#, true),
        (
            r#"width="100%" height=800 padding=16 box-sizing="content-box""#,
            false,
        ),
    ] {
        let source =
            (APP.replace("SPLIT", "")).replace("position=\"absolute\" inset=0", attributes);
        // Too narrow to split until the owner layout is on, so its trial is the owner layout's
        let mut p = owners(boot_source(800., &source));
        assert!(state(&mut p).is_null());
        assert_eq!(p.resize(1200., 800.), None);
        assert_eq!(state(&mut p).is_null(), !splits, "{attributes}");
        assert_eq!(p.after_commit(), None);
        assert_eq!(state(&mut p).is_null(), !splits, "{attributes}");
        let logs = p.host.agent(r#"{"op":"logs"}"#);
        let refusals = usize::from(!splits);
        assert_eq!(logs.matches("cannot narrow").count(), refusals, "{logs}");
    }
}

#[test]
fn under_the_owner_layout_each_pane_clears_only_the_cutout_on_its_outer_edge() {
    let source = APP.replace("SPLIT", "280")
        .replace("main navigationKey", r#"main viewport-fit="cover" navigationKey"#)
        .replace("column navigationKey=", r#"column navigationBar="none" navigationKey="#)
        .replace(r#"            input value=value"#, "            box height=20 width=\"100%\" testId=\"card\"\n            input value=value");
    let mut p = owners(boot_source(1200., &source));
    p.serve_windows(Box::new(SplitSurface));
    assert_eq!(p.serve_bars(Box::new(SplitSurface)), None);
    tap(&mut p, "a");
    p.tick(p.host.now() + 1000.);
    for (left, right) in [(52., 0.), (0., 52.), (0., 930.), (0., 0.)] {
        let window = Window {
            size: (1200., 800.),
            cutout: [0., right, 0., left],
            ..Default::default()
        };
        assert_eq!(p.set_window(window), None);
        p.frame();
        let safe_end = 1200.0_f32 - right;
        for (name, start, end) in [
            ("rows", left, safe_end.min(280.)),
            ("card", 281., safe_end.max(281.)),
        ] {
            let (x, _, w, _) = p.rect_of(id(&p, name)).unwrap();
            assert!(
                (x - start).abs() < 0.01 && (x + w - end).abs() < 0.01,
                "{name} with {left}/{right}: {x} + {w}"
            );
        }
    }
}

/// A split in a navigator the owners' pass does not visit still gives its
/// list its column, and its back button the cover the list's stack takes.
#[test]
fn under_the_owner_layout_a_split_in_another_navigator_gives_its_list_its_column() {
    let source = APP.replace("SPLIT", "")
        .replace("  view\n    main", "  view\n    column navigationBack=\"other-back\"\n      text \"Other navigator\"\n    main")
        .replace("            header", "            button id=\"other-back\" press=back testId=\"wrong-back\"\n              text \"Other Back\"\n            header");
    let source = source
        .replace(" navigate=follow", "")
        .replace(" navigationBack=\"back\"", " testId=\"navigator\"");
    let (head, body) = source.split_once("  view\n").unwrap();
    let source = format!(
        "{head}  view\n    box width=\"100%\" height=\"100%\"\n{}",
        body.lines()
            .map(|line| format!("  {line}\n"))
            .collect::<String>()
    );
    let mut p = owners(boot_source(1200., &source));
    p.host.apply_test_ops(&[exact_kernel::Op::SetProp {
        id: id(&p, "navigator"),
        prop: PropId::NavigationBack,
        value: exact_kernel::PropValue::Str("back".into()),
    }]);
    assert_eq!(p.host.commit(&[], None), None);
    let home = id(&p, "route-home");
    p.host.navigation.stack = Some(vec![home]);
    assert_eq!(p.after_commit(), None);
    act(&mut p, "open", vec![exact_runner::Value::str("a")]);
    let item = id(&p, "route-item");
    p.host.navigation.stack = Some(vec![home, item]);
    assert_eq!(p.after_commit(), None);
    assert!(!state(&mut p).is_null(), "it splits");
    assert_eq!(
        block(&p, home),
        Some((BlockAxis::Is(320.), BlockAxis::Is(800.)))
    );
    assert_eq!(cover(&p, id(&p, "back-item")), Some(HostCover::Whole));
    assert_eq!(cover(&p, id(&p, "wrong-back")), None);
}
