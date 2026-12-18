"""ctrl+v: paste text, or pass the key on when the clipboard has no text.

kitty can only paste text. With a screenshot on the clipboard, Claude Code has to get
the ctrl+v itself: it then reads the image from the clipboard.
"""
from kittens.tui.handler import result_handler


def main(args):
    pass


@result_handler(no_ui=True)
def handle_result(args, answer, target_window_id, boss):
    from kitty.clipboard import get_clipboard_string

    if get_clipboard_string():
        boss.paste_from_clipboard()
        return
    window = boss.window_id_map.get(target_window_id)
    if window is not None:
        window.write_to_child(b"\x16")  # ctrl+v
