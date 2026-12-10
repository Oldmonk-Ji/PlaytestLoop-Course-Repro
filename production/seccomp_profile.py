"""Compile the candidate recorder's namespace and kernel-operation seccomp policy."""
import ctypes as c
import errno
import os
import sys

C = c.CDLL("libseccomp.so.2")
C.seccomp_init.argtypes = [c.c_uint32]
C.seccomp_init.restype = c.c_void_p
C.seccomp_syscall_resolve_name.argtypes = [c.c_char_p]
C.seccomp_rule_add_array.argtypes = [c.c_void_p,c.c_uint32,c.c_int,c.c_uint,c.c_void_p]
C.seccomp_export_bpf.argtypes = [c.c_void_p,c.c_int]
C.seccomp_release.argtypes = [c.c_void_p]
ERRNO = 0x00050000


class Compare(c.Structure):
    _fields_ = [("arg",c.c_uint),("op",c.c_uint),("mask",c.c_uint64),("value",c.c_uint64)]


def main():
    context=C.seccomp_init(0x7fff0000)
    if not context:
        raise RuntimeError("libseccomp initialization failed")
    try:
        def deny(name, code=errno.EPERM, comparison=None):
            number=C.seccomp_syscall_resolve_name(name.encode("ascii"))
            if number<0 or C.seccomp_rule_add_array(context,ERRNO|code,number,int(comparison is not None),
                                                   c.byref(comparison) if comparison else None)!=0:
                raise RuntimeError(f"could not seal syscall {name}")
        for name in ("mount","umount2","pivot_root","chroot","open_tree","move_mount","mount_setattr",
                     "fsopen","fsconfig","fsmount","fspick","setns","unshare","bpf","ptrace","process_vm_readv",
                     "process_vm_writev","kexec_load","kexec_file_load","init_module","finit_module",
                     "delete_module","reboot","swapon","swapoff","perf_event_open","userfaultfd","io_uring_setup",
                     "iopl","ioperm","keyctl","add_key","request_key","open_by_handle_at"):
            deny(name)
        deny("clone3",errno.ENOSYS)
        for flag in (0x00020000,0x02000000,0x04000000,0x08000000,0x10000000,0x20000000,0x40000000):
            deny("clone",comparison=Compare(0,7,flag,flag))
        with open(sys.argv[1],"xb") as handle:
            if C.seccomp_export_bpf(context,handle.fileno())!=0:
                raise RuntimeError("seccomp export failed")
    finally:
        C.seccomp_release(context)


if __name__=="__main__":
    main()
