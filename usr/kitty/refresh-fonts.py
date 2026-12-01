import ctypes

from kittens.tui.handler import result_handler


def main(args):
    pass


@result_handler(no_ui=True)
def handle_result(args, result, target_window_id, boss):
    # Config reload alone retains Fontconfig's pre-install font inventory.
    fontconfig = ctypes.CDLL(args[1])
    if not fontconfig.FcInitReinitialize():
        boss.show_error("Font refresh failed", "Fontconfig could not reload its font inventory.")
        return
    boss.load_config_file()
